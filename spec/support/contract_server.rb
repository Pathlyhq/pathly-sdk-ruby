# frozen_string_literal: true

require "json"
require "time"
require "uri"

# Server simulated from the OpenAPI contract of the Pathly API.
#
# spec/fixtures/openapi.json holds the operations this SDK calls, taken from
# the contract the API publishes (/public/openapi.json). Plugged in as the
# client transport (+http_request:+), the server refuses any call the
# contract does not describe: unknown route or method, undeclared query
# parameter, malformed path id, body field that is missing, unknown, of the
# wrong type or outside its enum. A client that drifts from the API therefore
# fails here instead of in production.
class ContractServer
  UUID = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i.freeze
  Call = Struct.new(:operation_id, :method, :path, :query, :idempotency_key, :body, keyword_init: true)

  attr_reader :calls, :violations

  def initialize
    doc = JSON.parse(File.read(File.join(__dir__, "..", "fixtures", "openapi.json")))
    @routes = doc["paths"].flat_map do |template, item|
      regex = Regexp.new("\\A#{template.gsub(/\{[^}]+\}/, '([^/]+)')}\\z")
      item.map { |method, op| { method: method.upcase, regex: regex, op: op } }
    end
    @calls = []
    @violations = []
    @handlers = {}
  end

  def operation_ids
    @routes.map { |r| r[:op]["operationId"] }
  end

  # +handler+ receives the Call and returns the body, or [status, body].
  def on(operation_id, &handler)
    raise ArgumentError, "#{operation_id} is not in the contract" unless operation_ids.include?(operation_id)

    @handlers[operation_id] = handler
  end

  def last
    @calls.last
  end

  # Errors of +value+ against +schema+, empty when it conforms.
  def self.validate(value, schema, at = "body")
    return(schema["nullable"] ? [] : ["#{at}: null not allowed"]) if value.nil?
    return ["#{at}: #{value.inspect} not in enum"] if schema["enum"] && !schema["enum"].include?(value)

    case schema["type"]
    when "string"
      return ["#{at}: string expected"] unless value.is_a?(String)

      format_errors(value, schema["format"], at)
    when "integer"
      value.is_a?(Integer) ? [] : ["#{at}: integer expected"]
    when "number"
      value.is_a?(Numeric) ? [] : ["#{at}: number expected"]
    when "boolean"
      [true, false].include?(value) ? [] : ["#{at}: boolean expected"]
    when "array"
      return ["#{at}: array expected"] unless value.is_a?(Array)

      value.each_with_index.flat_map { |item, i| validate(item, schema["items"] || {}, "#{at}.#{i}") }
    when "object"
      return ["#{at}: object expected"] unless value.is_a?(Hash)

      props = schema["properties"] || {}
      errors = (schema["required"] || []).reject { |k| value.key?(k) }.map { |k| "#{at}.#{k}: required" }
      value.each do |k, v|
        if props.key?(k)
          errors.concat(validate(v, props[k], "#{at}.#{k}"))
        elsif schema["additionalProperties"] == false
          errors << "#{at}.#{k}: not in the contract"
        end
      end
      errors
    else
      []
    end
  end

  def self.format_errors(value, format, at)
    ok = case format
         when "uuid" then UUID.match?(value)
         when "email" then /\A[^@\s]+@[^@\s]+\z/.match?(value)
         when "date-time" then date_time?(value)
         when "uri" then %r{\Ahttps?://}.match?(value)
         else true
         end
    ok ? [] : ["#{at}: not a #{format}"]
  end

  def self.date_time?(value)
    Time.iso8601(value)
    true
  rescue ArgumentError
    false
  end

  # The client transport: (method, path, payload, idempotency_key) -> [status, body, headers].
  def call(method, full_path, payload, idempotency_key)
    uri = URI.parse(full_path)
    path = uri.path
    route = @routes.find { |r| r[:method] == method && r[:regex].match?(path) }
    return reject(method, path, "operation not in the contract") unless route

    op = route[:op]
    params = op["parameters"] || []
    errors = []
    values = route[:regex].match(path).captures
    params.select { |p| p["in"] == "path" }.each_with_index do |p, i|
      errors.concat(self.class.validate(URI.decode_www_form_component(values[i].to_s), p["schema"] || {}, "path.#{p['name']}"))
    end

    query = uri.query ? URI.decode_www_form(uri.query).to_h : {}
    query.each do |k, v|
      declared = params.find { |p| p["in"] == "query" && p["name"] == k }
      unless declared
        errors << "query.#{k}: not in the contract"
        next
      end
      schema = declared["schema"] || {}
      typed = schema["type"] == "integer" && v.match?(/\A\d+\z/) ? v.to_i : v
      errors.concat(self.class.validate(typed, schema, "query.#{k}"))
    end
    if idempotency_key && params.none? { |p| p["in"] == "header" && p["name"] == "Idempotency-Key" }
      errors << "header Idempotency-Key: not in the contract"
    end

    body = nil
    if payload && !payload.empty?
      begin
        body = JSON.parse(payload)
      rescue JSON::ParserError
        errors << "body: not JSON"
      end
    end
    schema = op.dig("requestBody", "content", "application/json", "schema")
    has_body = payload && !payload.empty?
    if schema && !has_body
      errors << "body: required"
    elsif !schema && has_body
      errors << "body: the operation takes none"
    elsif schema
      errors.concat(self.class.validate(body, schema))
    end
    return reject(method, path, errors.join("; ")) unless errors.empty?

    recorded = Call.new(
      operation_id: op["operationId"], method: method, path: path,
      query: query, idempotency_key: idempotency_key, body: body
    )
    @calls << recorded
    handler = @handlers[op["operationId"]]
    out = handler ? handler.call(recorded) : {}
    status = op["responses"].keys.map(&:to_s).find { |c| c.start_with?("2") }.to_i
    status, out = out if out.is_a?(Array) && out.size == 2 && out[0].is_a?(Integer)
    [status, JSON.generate(out), {}]
  end

  private

  def reject(method, path, message)
    @violations << "#{method} #{path}: #{message}"
    [400, JSON.generate({ "error" => message }), {}]
  end
end
