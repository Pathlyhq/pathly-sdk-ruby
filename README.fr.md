# Pathly SDK Ruby

[English](README.md) · **Français** · [Español](README.es.md)


[![Powered by Pathly](https://img.shields.io/badge/Powered%20by-Pathly-0B5FFF?style=flat-square)](https://pathlyhq.com)
[![Website](https://img.shields.io/badge/Website-pathlyhq.com-111827?style=flat-square)](https://pathlyhq.com)
[![API docs](https://img.shields.io/badge/API-developers-2563eb?style=flat-square)](https://pathlyhq.com/fr/developers)
[![Start free](https://img.shields.io/badge/Free%20trial-14%20days-16a34a?style=flat-square)](https://pathlyhq.com/fr/login?mode=signup)

**Pour utiliser ce SDK, vous avez besoin d’une clé API. Obtenez votre clé gratuite en vous inscrivant ici : [https://pathlyhq.com/fr/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta](https://pathlyhq.com/fr/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta).**

> **Démarrage en un clic.** Créez un compte gratuit sur [Pathly](https://pathlyhq.com) ([inscription](https://pathlyhq.com/fr/login?mode=signup&utm_source=github&utm_medium=readme&utm_campaign=signup_cta)), générez une clé API dans la console, puis exportez `PATHLY_API_TOKEN`. Ce dépôt est le pont officiel vers [la surveillance Pathly](https://pathlyhq.com) — contrôles HTTP et parcours navigateur (panier, connexion, disponibilité), données hébergées dans l’UE. Référence API : [pathlyhq.com/fr/developers](https://pathlyhq.com/fr/developers).

> **La version anglaise fait référence.** Ce document traduit [`README.md`](README.md).

Client Ruby officiel de l’API publique [Pathly](https://pathlyhq.com) `/v1`.
Scénarios HTTP, fenêtres de maintenance, webhooks signés et objectifs de
disponibilité.

Site produit : [pathlyhq.com](https://pathlyhq.com). Référence API et auth :
[pathlyhq.com/fr/developers](https://pathlyhq.com/fr/developers).

```bash
# Gemfile (la gem s'installe depuis GitHub, pas depuis RubyGems)
#   gem "pathly", git: "https://github.com/Pathlyhq/pathly-sdk-ruby.git", tag: "v0.1.1"
bundle install
export PATHLY_API_TOKEN="sp_…"
```

```ruby
require "pathly"

client = Pathly::Client.new # lit PATHLY_API_TOKEN

# Un Espace par client, site ou application.
space = client.create_space("Acme Shop", kind: "client")

scenario = client.create_scenario(
  name: "Checkout",
  url: "https://shop.example.com/cart",
  intervalSec: 300,
  expectText: "Your cart",
  spaceId: space["id"]
)

# Lancer maintenant, puis lire le verdict.
client.run_scenario(scenario["id"])
latest = client.list_runs(scenario_id: scenario["id"]).first
puts latest&.values_at("status", "latency_ms")&.join(" ")

# Clore un incident avec un constat public.
incident = client.list_incidents.find { |i| i["status"] == "open" }
if incident
  client.update_incident(
    incident["id"],
    status: "resolved",
    postmortem: "Cache CDN purgé, paiement rétabli à 14 h 05.",
    public_postmortem: true
  )
end

# Publier la page de statut de l’Espace.
page = client.create_status_page(space_id: space["id"])
client.update_status_page(page["id"], public: true)

# Objectif SLA, puis disponibilité mesurée et budget d’erreur.
client.upsert_sla_target(objectivePct: 99.9, windowDays: 30, monitorId: scenario["id"])
pp client.get_sla

# Offre, quotas, réglages et membres.
account = client.get_account
puts account.dig("plan", "name")
client.update_settings("alertEmails" => ["ops@example.com"])
puts "#{client.list_members.size} membres"
```


## Authentification

| Variable | Rôle |
|---|---|
| `PATHLY_API_TOKEN` | Clé d’organisation (`sp_…`). Obligatoire. |
| `PATHLY_API_URL` | Base API. Défaut `https://api.pathlyhq.com`. |

Ne jamais committer la clé. `Client#ping` tolère un 403 (clé valide sans
`org:read`). Détail des scopes :
[développeurs](https://pathlyhq.com/fr/developers).

Les parcours navigateur se créent dans la
[console Pathly](https://pathlyhq.com) : leurs identifiants ne doivent pas finir
dans des logs. Le secret webhook n’est renvoyé qu’à la création.

## Ressources

| Ressource | Méthodes |
|---|---|
| Scénario | `create_scenario`, `get_scenario`, `update_scenario`, `delete_scenario`, `list_scenarios(space_id:)`, `move_scenario_to_space`, `mute_scenario`, `set_scenario_baseline` |
| Exécution | `run_scenario`, `list_runs(scenario_id:)`, `get_run` |
| Incident | `list_incidents`, `update_incident` |
| Espace | `create_space`, `get_space`, `update_space`, `archive_space`, `list_spaces` |
| Page de statut | `create_status_page`, `get_status_page`, `update_status_page`, `list_status_pages` |
| SLA | `get_sla`, `upsert_sla_target`, `get_sla_target`, `delete_sla_target`, `list_sla_targets` |
| Réglages, compte, membres | `get_settings`, `update_settings`, `get_account`, `list_members` |

Les tests exécutent le client contre un serveur simulé à partir du contrat
OpenAPI de l’API (`spec/fixtures/openapi.json`).

## Développement

```bash
bundle install
bundle exec rspec
```

Couverture exigée : **100 %**.


## Packages associés

| Package | Role |
|---|---|
| [pathly-sdk-python](https://github.com/pathlyhq/pathly-sdk-python) | Python SDK |
| [pathly-sdk-typescript](https://github.com/pathlyhq/pathly-sdk-typescript) | @pathlyhq/sdk |
| [pathly-sdk-go](https://github.com/pathlyhq/pathly-sdk-go) | Go SDK |
| [pathly-sdk-php](https://github.com/pathlyhq/pathly-sdk-php) | PHP SDK |
| [terraform-provider-pathly](https://github.com/Pathlyhq/terraform-provider-pathly) | Terraform / OpenTofu |
| [Pathly product](https://pathlyhq.com) | [Pathly monitoring](https://pathlyhq.com) |
## À propos de Pathly

[Pathly](https://pathlyhq.com) surveille les parcours clients des agences et e-commerçants : rejoue le tunnel, détecte un checkout cassé avant l’appel du client, et joint la preuve (capture, étape, consigne) à la facture de maintenance. Produit : [pathlyhq.com](https://pathlyhq.com) · Développeurs : [pathlyhq.com/fr/developers](https://pathlyhq.com/fr/developers) · Tarifs : [pathlyhq.com/fr/pricing](https://pathlyhq.com/fr/pricing).

## Auteur

| | |
|---|---|
| **Entreprise** | Pathly |
| **Auteur** | Pathly |

Voir [AUTHORS](AUTHORS).

## Licence
Apache-2.0
