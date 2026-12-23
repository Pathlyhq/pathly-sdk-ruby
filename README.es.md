# Pathly Ruby SDK

[English](README.md) · [Français](README.fr.md) · **Español**


[![Powered by Pathly](https://img.shields.io/badge/Powered%20by-Pathly-0B5FFF?style=flat-square)](https://pathlyhq.com)
[![Website](https://img.shields.io/badge/Website-pathlyhq.com-111827?style=flat-square)](https://pathlyhq.com)
[![API docs](https://img.shields.io/badge/API-developers-2563eb?style=flat-square)](https://pathlyhq.com/es/developers)
[![Start free](https://img.shields.io/badge/Free%20trial-14%20days-16a34a?style=flat-square)](https://pathlyhq.com/es/login?mode=signup)

**Para usar este SDK necesita una clave API. Obtenga su clave gratuita registrándose aquí: [https://pathlyhq.com/es/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta](https://pathlyhq.com/es/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta).**

> **Empiece en un clic.** Cree una cuenta gratuita en [Pathly](https://pathlyhq.com) ([registro](https://pathlyhq.com/es/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta)), genere una clave API en la consola y exporte `PATHLY_API_TOKEN`. Este repositorio es el puente oficial hacia [la monitorización Pathly](https://pathlyhq.com): comprobaciones HTTP y de navegador (carrito, login, disponibilidad), con datos en la UE. Referencia API: [pathlyhq.com/es/developers](https://pathlyhq.com/es/developers).

> **La versión en inglés es la referencia.** Este documento traduce [`README.md`](README.md).

Cliente Ruby oficial de la API pública [Pathly](https://pathlyhq.com) `/v1`.
Gestione escenarios de monitorización HTTP, ventanas de mantenimiento, webhooks
firmados de salida y objetivos SLA desde scripts, trabajos Sidekiq y CI.

Sitio del producto: [pathlyhq.com](https://pathlyhq.com). Referencia API y auth:
[pathlyhq.com/es/developers](https://pathlyhq.com/es/developers).

```bash
# Gemfile (la gema se instala desde GitHub, no desde RubyGems)
#   gem "pathly", git: "https://github.com/Pathlyhq/pathly-sdk-ruby.git", tag: "v0.1.1"
bundle install
export PATHLY_API_TOKEN="sp_…"
```

```ruby
require "pathly"

client = Pathly::Client.new # lee PATHLY_API_TOKEN

# Un Espacio por cliente, sitio o aplicación.
space = client.create_space("Acme Shop", kind: "client")

scenario = client.create_scenario(
  name: "Checkout",
  url: "https://shop.example.com/cart",
  intervalSec: 300,
  expectText: "Your cart",
  spaceId: space["id"]
)

# Ejecutar ahora y leer el veredicto.
client.run_scenario(scenario["id"])
latest = client.list_runs(scenario_id: scenario["id"]).first
puts latest&.values_at("status", "latency_ms")&.join(" ")

# Cerrar un incidente con un informe público.
incident = client.list_incidents.find { |i| i["status"] == "open" }
if incident
  client.update_incident(
    incident["id"],
    status: "resolved",
    postmortem: "Caché CDN purgada, pago restablecido a las 14:05.",
    public_postmortem: true
  )
end

# Publicar la página de estado del Espacio.
page = client.create_status_page(space_id: space["id"])
client.update_status_page(page["id"], public: true)

# Objetivo SLA, luego disponibilidad medida y presupuesto de error.
client.upsert_sla_target(objectivePct: 99.9, windowDays: 30, monitorId: scenario["id"])
pp client.get_sla

# Plan, cuotas, ajustes y miembros.
account = client.get_account
puts account.dig("plan", "name")
client.update_settings("alertEmails" => ["ops@example.com"])
puts "#{client.list_members.size} miembros"
```


## Autenticación

| Variable | Propósito |
|---|---|
| `PATHLY_API_TOKEN` | Clave de API de la organización (prefijo `sp_`). Obligatoria. |
| `PATHLY_API_URL` | Base de la API. Por defecto `https://api.pathlyhq.com`. |

Nunca codifique el token en el control de versiones. Prefiera el entorno, o un
almacén de secretos inyectado en tiempo de ejecución. Lista completa de scopes:
[desarrolladores](https://pathlyhq.com/es/developers).

### Scopes mínimos

| Grupo de métodos | Scopes |
|---|---|
| Escenarios | `scenarios:read`, `scenarios:write` |
| Ejecuciones | `runs:read`, `runs:trigger` (`run_scenario`) |
| Incidentes | `incidents:read`, `incidents:write` |
| Espacios, ajustes, cuenta | `org:read`, `org:write` |
| Páginas de estado | `status:read`, `status:write` |
| Miembros | `members:read` |
| Webhooks | `alerting:read`, `alerting:write` |
| Ventanas de mantenimiento | `maintenance:read`, `maintenance:write` |
| SLA y objetivos SLA | `sla:read`, `sla:write` |

`Client#ping` llama a `/v1/usage` y **acepta HTTP 403**: la clave es válida pero
carece de `org:read`. Así se mantiene el menor privilegio para claves solo de
escenarios.

## Qué gestiona este SDK

| Recurso | Métodos |
|---|---|
| Escenario (HTTP) | `create_scenario`, `get_scenario`, `update_scenario`, `delete_scenario`, `list_scenarios(space_id:)`, `move_scenario_to_space`, `mute_scenario`, `set_scenario_baseline` |
| Ejecución | `run_scenario`, `list_runs(scenario_id:)`, `get_run` (enlace firmado a la captura del paso fallido) |
| Incidente | `list_incidents`, `update_incident` (cerrar, reabrir, informe, publicar) |
| Espacio | `create_space`, `get_space`, `update_space`, `archive_space`, `list_spaces` |
| Página de estado | `create_status_page`, `get_status_page`, `update_status_page`, `list_status_pages` |
| SLA | `get_sla` (medición), `upsert_sla_target`, `get_sla_target`, `delete_sla_target`, `list_sla_targets` |
| Ajustes | `get_settings`, `update_settings` |
| Cuenta | `get_account` (organización, plan, cuotas) |
| Miembro | `list_members` (solo lectura) |
| Ventana de mantenimiento | `create_maintenance_window`, `get_maintenance_window`, `delete_maintenance_window`, `list_maintenance_windows` |
| Webhook | `create_webhook`, `get_webhook`, `delete_webhook`, `list_webhooks` |

Los recorridos de navegador **no** se gestionan aquí: sus pasos llevan
credenciales de acceso que acabarían en logs o tickets. Créelos en la
[consola Pathly](https://pathlyhq.com).

El **secret** del webhook se devuelve una sola vez en la creación. Guárdelo en
un vault de inmediato. La API nunca devuelve la URL de destino en lectura, solo
`urlFingerprint`.

## Comportamiento

- Las creaciones envían un `Idempotency-Key` (UUID generado automáticamente salvo que pase uno).
- HTTP 429 y 5xx respetan `Retry-After` (tope de 90 segundos, cuatro intentos).
- HTTP 404 lanza `Pathly::NotFoundError` (helper `Pathly.not_found?(err)`).
- Sin dependencias de runtime de terceros (solo stdlib `net/http`).

## Desarrollo

```bash
bundle install
bundle exec rspec
```

Se exige cobertura al **100%** (SimpleCov).

## Paquetes relacionados

| Paquete | Rol |
|---|---|
| [pathly-sdk-python](https://github.com/pathlyhq/pathly-sdk-python) | Python `pathly` |
| [pathly-sdk-typescript](https://github.com/pathlyhq/pathly-sdk-typescript) | `@pathlyhq/sdk` |
| [pathly-postman](https://github.com/pathlyhq/pathly-postman) | Postman / OpenAPI explorers |
| [terraform-provider-pathly](https://github.com/Pathlyhq/terraform-provider-pathly) | Terraform / OpenTofu |

Referencia API: [pathlyhq.com/es/developers](https://pathlyhq.com/es/developers).

## Acerca de Pathly

[Pathly](https://pathlyhq.com) es monitorización sintética para agencias y e-commerce: reproduce el recorrido del cliente, detecta un checkout roto antes de la llamada, y deja la prueba (captura, paso, runbook) lista para la factura. Producto: [pathlyhq.com](https://pathlyhq.com) · Desarrolladores: [pathlyhq.com/es/developers](https://pathlyhq.com/es/developers) · Precios: [pathlyhq.com/es/pricing](https://pathlyhq.com/es/pricing).

## Autor

| | |
|---|---|
| **Empresa** | Pathly |
| **Autor** | Pathly |

Véase [AUTHORS](AUTHORS).

## Licencia
Apache-2.0
