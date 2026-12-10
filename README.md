# Pathly Ruby SDK

**English** · [Français](README.fr.md) · [Español](README.es.md)


[![Powered by Pathly](https://img.shields.io/badge/Powered%20by-Pathly-0B5FFF?style=flat-square)](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby)
[![Website](https://img.shields.io/badge/Website-pathlyhq.com-111827?style=flat-square)](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby)
[![API docs](https://img.shields.io/badge/API-developers-2563eb?style=flat-square)](https://pathlyhq.com/en/developers?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby)
[![Start free](https://img.shields.io/badge/Solo-start%20free-16a34a?style=flat-square)](https://pathlyhq.com/en/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby)
[![Checkout verified by Pathly](https://pathlyhq.com/api/v1/badge/pathlyhq.com.svg)](https://pathlyhq.com/en?src=badge&utm_source=github-readme&utm_medium=readme&utm_campaign=pathly-sdk-ruby)

**See also:** [AttackScout](https://attackscout.com/?utm_source=github-readme&utm_medium=readme&utm_campaign=pathly-sdk-ruby), a free external security audit of any website.

**To use this SDK, you need an API key. Get your free API key by signing up here: [https://pathlyhq.com/en/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta](https://pathlyhq.com/en/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta).**

> **Get started in one click.** Create a free account on [Pathly](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby) ([sign up](https://pathlyhq.com/en/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta)), create an API key in the console, then export `PATHLY_API_TOKEN`. This project is the official bridge to [Pathly monitoring](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby) — real-browser and HTTP checks for checkout, login and availability, with data hosted in the EU. Full API reference: [pathlyhq.com/en/developers](https://pathlyhq.com/en/developers?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby).

**Guides:** [Pathly with Ruby SDK](https://pathlyhq.com/en/developers/sdk-ruby?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby) · [Try a Flow on your own site, no account needed](https://pathlyhq.com/en/try-flow?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby)

Official Ruby client for the [Pathly](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby) public `/v1` API.
Manage HTTP monitoring scenarios, runs, incidents, Spaces, status pages, SLA
objectives and their measure, settings, account, members, maintenance windows
and signed outbound webhooks from scripts, Sidekiq jobs and CI.

Product site: [pathlyhq.com](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby). API reference and auth:
[pathlyhq.com/en/developers](https://pathlyhq.com/en/developers?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby).

```bash
gem install pathly
export PATHLY_API_TOKEN="sp_…"
```

```ruby
require "pathly"

client = Pathly::Client.new # reads PATHLY_API_TOKEN

# One Space per client, site or application.
space = client.create_space("Acme Shop", kind: "client")

scenario = client.create_scenario(
  name: "Checkout",
  url: "https://shop.example.com/cart",
  intervalSec: 300,
  expectText: "Your cart",
  spaceId: space["id"]
)

# Run it now, then read the verdict.
client.run_scenario(scenario["id"])
latest = client.list_runs(scenario_id: scenario["id"]).first
puts latest&.values_at("status", "latency_ms")&.join(" ")

# Close an incident with a public postmortem.
incident = client.list_incidents.find { |i| i["status"] == "open" }
if incident
  client.update_incident(
    incident["id"],
    status: "resolved",
    postmortem: "CDN cache purged, checkout back at 14:05.",
    public_postmortem: true
  )
end

# Publish the status page of the Space.
page = client.create_status_page(space_id: space["id"])
client.update_status_page(page["id"], public: true)

# SLA objective, then its measured uptime and error budget.
client.upsert_sla_target(objectivePct: 99.9, windowDays: 30, monitorId: scenario["id"])
pp client.get_sla

# Plan, quotas, settings and members.
account = client.get_account
puts account.dig("plan", "name")
client.update_settings("alertEmails" => ["ops@example.com"])
puts "#{client.list_members.size} members"
```


## Authentication

| Variable | Purpose |
|---|---|
| `PATHLY_API_TOKEN` | Organization API key (`sp_` prefix). Required. |
| `PATHLY_API_URL` | API base. Defaults to `https://api.pathlyhq.com`. |

Never hard-code the token in source control. Prefer the environment, or a secret
store injected at runtime. Full scope list:
[developers](https://pathlyhq.com/en/developers?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby).

### Minimum scopes

| Method group | Scopes |
|---|---|
| Scenarios | `scenarios:read`, `scenarios:write` |
| Runs | `runs:read`, `runs:trigger` (`run_scenario`) |
| Incidents | `incidents:read`, `incidents:write` |
| Spaces, settings, account | `org:read`, `org:write` |
| Status pages | `status:read`, `status:write` |
| Members | `members:read` |
| Webhooks | `alerting:read`, `alerting:write` |
| Maintenance windows | `maintenance:read`, `maintenance:write` |
| SLA and SLA targets | `sla:read`, `sla:write` |

`Client#ping` calls `/v1/usage` and **accepts HTTP 403**: the key is valid but
lacks `org:read`. That keeps least privilege for scenario-only keys.

## What this SDK manages

| Resource | Methods |
|---|---|
| Scenario (HTTP) | `create_scenario`, `get_scenario`, `update_scenario`, `delete_scenario`, `list_scenarios(space_id:)`, `move_scenario_to_space`, `mute_scenario`, `set_scenario_baseline` |
| Run | `run_scenario`, `list_runs(scenario_id:)`, `get_run` (signed screenshot link of a failed step) |
| Incident | `list_incidents`, `update_incident` (resolve, reopen, postmortem, publish) |
| Space | `create_space`, `get_space`, `update_space`, `archive_space`, `list_spaces` |
| Status page | `create_status_page`, `get_status_page`, `update_status_page`, `list_status_pages` |
| SLA | `get_sla` (measured), `upsert_sla_target`, `get_sla_target`, `delete_sla_target`, `list_sla_targets` |
| Settings | `get_settings`, `update_settings` |
| Account | `get_account` (organization, plan, quotas) |
| Member | `list_members` (read only) |
| Maintenance window | `create_maintenance_window`, `get_maintenance_window`, `delete_maintenance_window`, `list_maintenance_windows` |
| Webhook | `create_webhook`, `get_webhook`, `delete_webhook`, `list_webhooks` |

Methods return the API JSON as Hashes. Runs and incidents keep the API's
snake_case keys (`monitor_id`, `latency_ms`, `opened_at`).

Browser journeys are **not** managed here: their steps carry login credentials
that would end up in logs or tickets. Create them in the
[Pathly console](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby).

The webhook **secret** is returned once at creation time. Store it in a vault
immediately. The API never returns the destination URL on read, only
`urlFingerprint`.

## Behavior

- Creates send an `Idempotency-Key` (auto-generated UUID unless you pass one).
- HTTP 429 and 5xx honor `Retry-After` (capped at 90 seconds, four attempts).
- HTTP 404 raises `Pathly::NotFoundError` (`Pathly.not_found?(err)` helper).
- Zero third-party runtime dependencies (stdlib `net/http` only).

Tests run the client against a server simulated from the API OpenAPI contract
(`spec/fixtures/openapi.json`): a call the contract does not describe fails CI.

## Development

```bash
bundle install
bundle exec rspec
```

Coverage is required at **100%** (SimpleCov).

## Related packages

| Package | Role |
|---|---|
| [pathly-sdk-python](https://github.com/pathlyhq/pathly-sdk-python) | Python `pathly` |
| [pathly-sdk-typescript](https://github.com/pathlyhq/pathly-sdk-typescript) | `@pathlyhq/sdk` |
| [pathly-postman](https://github.com/pathlyhq/pathly-postman) | Postman / OpenAPI explorers |
| [terraform-provider-pathly](https://github.com/Pathlyhq/terraform-provider-pathly) | Terraform / OpenTofu |

API reference: [pathlyhq.com/en/developers](https://pathlyhq.com/en/developers?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby).

## About Pathly

[Pathly](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby) is synthetic monitoring for agencies and e-commerce: replay the customer journey, catch broken checkouts before your clients call, and keep evidence (screenshot, step, runbook) ready for the invoice. Product: [pathlyhq.com](https://pathlyhq.com/en?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby) · Developers: [pathlyhq.com/en/developers](https://pathlyhq.com/en/developers?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby) · Status & pricing: [pathlyhq.com/en/pricing](https://pathlyhq.com/en/pricing?utm_source=github&utm_medium=readme&utm_campaign=pathly-sdk-ruby).

## Author

| | |
|---|---|
| **Company** | Pathly |
| **Author** | Pathly |

See [AUTHORS](AUTHORS).

## License
Apache-2.0
