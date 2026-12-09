# frozen_string_literal: true

require "pathly"
require_relative "support/contract_server"

# The SDK against a server simulated from the API contract (see
# spec/support/contract_server.rb). Every operation of the contract must be
# called once, so a route added to the SDK without its contract, or the other
# way round, breaks the build.
RSpec.describe "Pathly::Client against the API contract" do
  scenario_id = "11111111-1111-4111-8111-111111111111"
  run_id = "22222222-2222-4222-8222-222222222222"
  incident_id = "33333333-3333-4333-8333-333333333333"
  space_id = "44444444-4444-4444-8444-444444444444"
  page_id = "55555555-5555-4555-8555-555555555555"
  webhook_id = "66666666-6666-4666-8666-666666666666"
  window_id = "77777777-7777-4777-8777-777777777777"
  target_id = "88888888-8888-4888-8888-888888888888"

  let(:server) { ContractServer.new }
  let(:client) { Pathly::Client.new(token: "test-token", sleep: ->(_) {}, http_request: server) }

  it "calls every operation of the contract without a violation" do
    s = server
    c = client

    # Scenarios and Space filing.
    s.on("post_v1_scenarios") { |call| [201, { "id" => scenario_id }.merge(call.body)] }
    created = c.create_scenario(
      name: "Checkout", type: "http", url: "https://shop.example.com/", intervalSec: 300, spaceId: space_id
    )
    expect(created["spaceId"]).to eq(space_id)
    expect(s.last.idempotency_key).not_to be_nil

    s.on("get_v1_scenarios__id_") { { "id" => scenario_id, "spaceId" => nil } }
    expect(c.get_scenario(scenario_id)["spaceId"]).to be_nil

    s.on("patch_v1_scenarios__id_") { |call| { "id" => scenario_id }.merge(call.body) }
    c.update_scenario(scenario_id, name: "Checkout 2")
    expect(c.move_scenario_to_space(scenario_id, nil)["spaceId"]).to be_nil
    expect(s.last.body).to eq({ "spaceId" => nil })

    s.on("get_v1_scenarios") { |call| { "items" => [{ "id" => scenario_id, "spaceId" => call.query["space_id"] }] } }
    expect(c.list_scenarios(space_id: space_id)[0]["spaceId"]).to eq(space_id)
    expect(s.last.query).to eq({ "limit" => "200", "space_id" => space_id })
    c.list_scenarios
    expect(s.last.query).to eq({ "limit" => "200" })

    c.mute_scenario(scenario_id, "2099-01-01T00:00:00Z")
    s.on("post_v1_scenarios__id__baseline") { { "ok" => true, "baselineRunId" => run_id } }
    expect(c.set_scenario_baseline(scenario_id)["baselineRunId"]).to eq(run_id)
    c.delete_scenario(scenario_id)

    # Runs.
    s.on("post_v1_scenarios__id__run") { { "ok" => true, "queued" => true, "jobId" => "job-1" } }
    expect(c.run_scenario(scenario_id)["queued"]).to eq(true)
    s.on("get_v1_runs") do |call|
      if call.query["cursor"]
        { "items" => [{ "id" => run_id, "status" => "ok" }] }
      else
        { "items" => [{ "id" => run_id, "status" => "fail" }], "nextCursor" => "next" }
      end
    end
    expect(c.list_runs(scenario_id: scenario_id).map { |r| r["status"] }).to eq(%w[fail ok])
    expect(s.last.query["scenarioId"]).to eq(scenario_id)
    c.list_runs
    expect(s.last.query).not_to have_key("scenarioId")
    s.on("get_v1_runs__id_") { { "id" => run_id, "status" => "fail", "screenshotUrl" => "https://api.example/s" } }
    expect(c.get_run(run_id)["screenshotUrl"]).to eq("https://api.example/s")

    # Incidents and members.
    s.on("get_v1_incidents") { { "items" => [{ "id" => incident_id, "status" => "open" }] } }
    expect(c.list_incidents[0]["status"]).to eq("open")
    s.on("patch_v1_incidents__id_") { |call| { "item" => { "id" => incident_id }.merge(call.body) } }
    closed = c.update_incident(incident_id, status: "resolved", postmortem: "CDN purge", public_postmortem: true)
    expect(closed["status"]).to eq("resolved")
    expect(s.last.body).to eq({ "status" => "resolved", "postmortem" => "CDN purge", "publicPostmortem" => true })
    s.on("get_v1_members") { { "items" => [{ "id" => "u1", "email" => "ops@example.com", "role" => "owner" }] } }
    expect(c.list_members[0]["role"]).to eq("owner")

    # Spaces.
    s.on("post_v1_spaces") { |call| [201, { "id" => space_id }.merge(call.body)] }
    expect(c.create_space("Client A", kind: "client")["kind"]).to eq("client")
    c.create_space("Client B")
    expect(s.last.body).to eq({ "name" => "Client B" })
    s.on("get_v1_spaces__id_") { { "id" => space_id, "scenarioIds" => [scenario_id] } }
    expect(c.get_space(space_id)["scenarioIds"]).to eq([scenario_id])
    s.on("patch_v1_spaces__id_") { |call| { "id" => space_id }.merge(call.body) }
    expect(c.update_space(space_id, name: "Client C")["name"]).to eq("Client C")
    s.on("get_v1_spaces") { { "items" => [{ "id" => space_id, "sites" => 1 }], "maxSpaces" => 5 } }
    expect(c.list_spaces[0]["sites"]).to eq(1)
    c.archive_space(space_id)

    # Status pages.
    page = { "id" => page_id, "kind" => "space", "spaceId" => space_id, "slug" => "acme/a", "public" => false }
    s.on("post_v1_status_pages") { |call| [201, page.merge(call.body)] }
    expect(c.create_status_page(space_id: space_id, idempotency_key: "idem-1")["kind"]).to eq("space")
    expect(s.last.idempotency_key).to eq("idem-1")
    c.create_status_page
    expect(s.last.body).to eq({})
    s.on("get_v1_status_pages__id_") { page }
    expect(c.get_status_page(page_id)["slug"]).to eq("acme/a")
    s.on("patch_v1_status_pages__id_") { |call| page.merge(call.body) }
    expect(c.update_status_page(page_id, public: true)["public"]).to eq(true)
    s.on("get_v1_status_pages") { { "items" => [page] } }
    expect(c.list_status_pages.size).to eq(1)

    # Settings, account, SLA.
    s.on("get_v1_settings") { { "settings" => { "timezone" => "Europe/Paris" } } }
    expect(c.get_settings["timezone"]).to eq("Europe/Paris")
    s.on("patch_v1_settings") { |call| { "settings" => call.body } }
    expect(c.update_settings(alertEmails: ["ops@example.com"], sslWarnDays: [30, 7])["sslWarnDays"]).to eq([30, 7])
    s.on("get_v1_account") do
      {
        "organization" => { "id" => "o", "name" => "Acme" }, "space" => nil,
        "plan" => { "id" => "solo", "name" => "Solo" },
        "quotas" => { "flow" => { "used" => 1, "limit" => 3, "remaining" => 2 } }
      }
    end
    expect(c.get_account.dig("quotas", "flow", "remaining")).to eq(2)
    s.on("get_v1_sla") { { "items" => [{ "id" => target_id, "objectivePct" => 99.9, "status" => { "state" => "ok" } }] } }
    expect(c.get_sla[0]["status"]).to eq({ "state" => "ok" })

    # 0.1 surface.
    s.on("post_v1_webhooks") { [201, { "id" => webhook_id, "secret" => "s" }] }
    c.create_webhook(url: "https://hooks.example.com/p", events: ["run.failed"])
    s.on("get_v1_webhooks__id_") { { "id" => webhook_id } }
    c.get_webhook(webhook_id)
    s.on("get_v1_webhooks") { { "items" => [{ "id" => webhook_id }] } }
    expect(c.list_webhooks.size).to eq(1)
    c.delete_webhook(webhook_id)
    s.on("post_v1_maintenance_windows") { [201, { "id" => window_id }] }
    c.create_maintenance_window(monitorId: scenario_id, startsAt: "2099-01-01T00:00:00Z", endsAt: "2099-01-01T01:00:00Z")
    s.on("get_v1_maintenance_windows__id_") { { "id" => window_id } }
    c.get_maintenance_window(window_id)
    expect(c.list_maintenance_windows).to eq([])
    c.delete_maintenance_window(window_id)
    s.on("put_v1_sla_targets") { { "id" => target_id } }
    c.upsert_sla_target(objectivePct: 99.9, windowDays: 30, monitorId: scenario_id)
    s.on("get_v1_sla_targets__id_") { { "id" => target_id } }
    c.get_sla_target(target_id)
    c.list_sla_targets
    c.delete_sla_target(target_id)
    s.on("get_v1_usage") { { "planId" => "solo" } }
    c.ping

    expect(s.violations).to eq([])
    expect(s.operation_ids - s.calls.map(&:operation_id)).to eq([])
  end

  it "makes the server refuse what the contract does not describe" do
    [
      ["PATCH", "/v1/spaces/#{space_id}", { "colour" => "red" }],
      ["GET", "/v1/nowhere", nil],
      ["GET", "/v1/runs/not-a-uuid", nil],
      ["GET", "/v1/runs?verbose=1", nil]
    ].each do |method, path, body|
      expect { client.request(method, path, body: body) }.to raise_error(Pathly::APIError) { |e|
        expect(e.status_code).to eq(400)
      }
    end
    expect(server.violations.size).to eq(4)
  end

  it "validates schema types" do
    schema = {
      "type" => "object", "required" => ["a"], "additionalProperties" => false,
      "properties" => {
        "a" => { "type" => "integer" },
        "b" => { "type" => "array", "items" => { "type" => "string", "format" => "email" } },
        "c" => { "type" => "string", "enum" => ["x"] },
        "d" => { "type" => "boolean" },
        "e" => { "type" => "number" },
        "f" => { "type" => "string", "format" => "date-time" }
      }
    }
    ok = { "a" => 1, "b" => ["a@b.c"], "c" => "x", "d" => true, "e" => 1.5, "f" => "2099-01-01T00:00:00Z" }
    expect(ContractServer.validate(ok, schema)).to eq([])
    bad = { "b" => ["nope"], "c" => "y", "d" => 1, "e" => "1", "f" => "x", "z" => 1 }
    expect(ContractServer.validate(bad, schema).size).to eq(7)
    expect(ContractServer.validate(nil, { "type" => "string" }).size).to eq(1)
  end
end
