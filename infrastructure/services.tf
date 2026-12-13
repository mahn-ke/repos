locals {
  generic = {
    ".github"            = ".github"
    "repos"              = "repos"
    "resources"          = "resources"
    "storage-management" = "storage-management"
    "ccchh-runner"       = "ccchh-runner"
  }
  subdomains = {
    for key, value in {
      "tfstate" = {
        skip_uptime_check = true
      }
      "uptime" = {}
      "ttrss"  = {}
      "cloud"  = {}
      "matrix" = {
        uptime_path = "/_matrix/static/"
      }
      "irc" = {}
      "sso" = {
        uptime_path = "/realms/sso.by.vincent.mahn.ke/account/"
      }
      "api.rustdesk" = {
        skip_uptime_check = true
      }
      "notifications" = {}
      "logging"       = {}
      "gamereleases" = {
        uptime_path = "/healthz"
      }
      "paperless" = {}
      "photos"    = {}
      "fitness"   = {}
      "reports"   = {}
      "pretix"    = {}
      "errors"    = {}
      "slides"    = {}
      "invoices"  = {}
      "wallpapers" = {
        skip_uptime_check = true
      }
      "teamsbg" = {
        skip_uptime_check = true
      }
      "kiosk.39c3" = {}
      "highscores.hackertours" = {
        uptime_path = "/healthz"
      }
      "multiplayer.hackertours" = {
        uptime_path = "/healthz"
      }
      "ratings.hackertours" = {
        uptime_path = "/healthz"
      }
      "cccbib"         = {}
      "mancala-client" = {}
      "crop"           = {}
      "forecast"       = {}
      "secrets"        = {}
      "rcon"           = {}
      "eurovision"     = {}
      "prometheus"     = {}
      "gdqreminder"    = {}
      "multiworld"     = {}
      "editor.photos" = {
        uptime_path = "/healthz"
      }
      "wazuh" = {
        uptime_path = "/app/login"
        # A deploy restarts indexer, manager and dashboard in turn; the dashboard answers only
        # after several minutes, so allow 10 minutes (10 x 60 s; the provider caps retries at 10)
        # before reporting it down
        uptime_max_retries    = 10
        uptime_retry_interval = 60
      }
    } : replace("${key}.by.vincent", ".", "-") => value
  }
  oauth_clients = {
    for key, value in {
      "ttrss" = {
        display_name               = "Tiny Tiny RSS"
        pkce_code_challenge_method = ""
        web_origins = [
          "https://ttrss.by.vincent.mahn.ke"
        ]
      }
      "cloud" = {
        display_name = "Nextcloud"
      }
      "errors" = {
        display_name               = "GlitchTip"
        pkce_code_challenge_method = ""
      }
      "containers" = {
        display_name               = "Portainer"
        pkce_code_challenge_method = ""
      }
      "fitness" = {
        display_name               = "wger"
        pkce_code_challenge_method = ""
      }
      "reports" = {
        display_name               = "Data Dashboard"
        pkce_code_challenge_method = ""
        valid_redirect_urls = [
          "http://localhost:8082/*",
          "https://reports.by.vincent.mahn.ke/*"
        ]
      }
      # Admin pages of the Hackertours console services; their OAUTH_URL Actions secret comes from highscores_console_oauth.
      "highscores.hackertours" = {
        display_name                    = "Hackertours Highscores"
        manage_oauth_url_actions_secret = false
        valid_redirect_urls = [
          "https://highscores.hackertours.by.vincent.mahn.ke/admin/callback"
        ]
      }
      "ratings.hackertours" = {
        display_name                    = "Hackertours Ratings"
        manage_oauth_url_actions_secret = false
        valid_redirect_urls = [
          "https://ratings.hackertours.by.vincent.mahn.ke/admin/callback"
        ]
      }
      "paperless" = {
        display_name = "Paperless"
      }
      "jellyfin" = {
        display_name = "Jellyfin"
        valid_redirect_urls = [
          "http://jellyfin.vincent.mahn.ke/*"
        ]
      }
      "photos" = {
        display_name = "Immich"
        valid_redirect_urls = [
          "app.immich:///oauth-callback",
          "https://editor.photos.by.vincent.mahn.ke/auth/callback",
          # Local development of editor-photos-by-vincent (PORT=3024 APP_BASE_URL=http://localhost:3024)
          "http://localhost:3024/auth/callback"
        ]
      }
      "matrix" = {
        display_name = "Matrix"
        valid_redirect_urls = [
          "https://matrix.by.vincent.mahn.ke/_synapse/client/oidc/callback"
        ]
        backchannel_logout_url = "https://matrix.by.vincent.mahn.ke/_synapse/client/oidc/backchannel_logout"
      }
      "secrets" = {
        display_name       = "Bitwarden"
        use_refresh_tokens = true
      }
      "prometheus" = {
        display_name               = "Prometheus"
        pkce_code_challenge_method = ""
        valid_redirect_urls = [
          "https://prometheus.by.vincent.mahn.ke/oauth2/callback"
        ]
      }
      "gdqreminder" = {
        display_name = "GDQ Reminder Backend"
      }
      "multiworld" = {
        display_name = "MultiWorldGG"
      }
      "gamereleases" = {
        display_name = "Game Releases"
      }
    } : "${replace(key, ".", "-")}-by-vincent" => value
  }
  nodejs = {
    "gamereleases-by-vincent"            = 3000
    "fah-break"                          = 3003
    "backup-trigger"                     = 3004
    "fitx-fetcher"                       = 3005
    "myfitnesspal-fetcher"               = 3006
    "slides-by-vincent"                  = 3009
    "wallpapers-by-vincent"              = 3010
    "kiosk-39c3-by-vincent"              = 3011
    "mancala-client-by-vincent"          = 3012
    "crop-by-vincent"                    = 3013
    "teamsbg-by-vincent"                 = 3014
    "forecast-by-vincent"                = 3015
    "rcon-by-vincent"                    = 3016
    "eurovision-by-vincent"              = 3017
    "gdqreminder-by-vincent"             = 3018
    "highscores-hackertours-by-vincent"  = 3021
    "multiplayer-hackertours-by-vincent" = 3022
    "ratings-hackertours-by-vincent"     = 3023
    "editor-photos-by-vincent"           = 3024
  }
  renovate_package_rules = {
    "cloud-by-vincent" = [{
      matchDatasources = ["docker"]
      matchPackageNames = [
        "ghcr.io/vimaster/nextcloud-sharelinkviewtracker",
        "ghcr.io/vimaster/nextcloud-paperlessforwarder"
      ]
      versioning = "semver"
      pinDigests = true
      automerge  = false
    }]
    "sso-by-vincent" = [{
      description       = "Keycloak upgrades can break Admin API access for every Terraform plan; review them"
      matchDatasources  = ["docker"]
      matchPackageNames = ["quay.io/keycloak/keycloak"]
      pinDigests        = true
      automerge         = false
      labels            = []
    }]
    "slides-by-vincent" = [{
      description       = "Keep Babel compatible with @rollup/plugin-babel's Babel 7 peer requirement"
      matchManagers     = ["npm"]
      matchPackageNames = ["@babel/core", "@babel/eslint-parser", "@babel/preset-env"]
      allowedVersions   = "<8.0.0"
    }]
    "wazuh-by-vincent" = [{
      description       = "Manager, indexer and dashboard must run the same version, and agents must not be newer; upgrade them together after review"
      matchDatasources  = ["docker"]
      matchPackageNames = ["wazuh/wazuh-manager", "wazuh/wazuh-indexer", "wazuh/wazuh-dashboard"]
      groupName         = "Wazuh"
      automerge         = false
    }]
  }
}

data "github_user" "current" {
  username = "ViMaSter"
}

module "general" {
  for_each = merge(local.generic, local.subdomains, local.oauth_clients, local.nodejs)
  source   = "./modules/general"
  providers = {
    github = github
  }

  repository_reference   = each.key
  user_vimaster          = data.github_user.current.id
  infrastructure_review  = each.key == "gdqreminder-by-vincent"
  renovate_package_rules = lookup(local.renovate_package_rules, each.key, [])
}

module "subdomain" {
  for_each = merge(local.subdomains, local.oauth_clients)
  source   = "./modules/subdomain"
  providers = {
    github = github
  }

  repository_name = module.general[each.key].repository_name
  user_vimaster   = data.github_user.current.id
}

module "oauth_client" {
  for_each = local.oauth_clients
  source   = "./modules/oauth_client"
  providers = {
    github   = github
    keycloak = keycloak
  }

  keycloak_realm_id          = data.keycloak_realm.sso_by_vincent_mahn_ke.id
  repository_name            = module.general[each.key].repository_name
  valid_redirect_urls        = lookup(each.value, "valid_redirect_urls", [])
  backchannel_logout_url     = lookup(each.value, "backchannel_logout_url", "")
  pkce_code_challenge_method = lookup(each.value, "pkce_code_challenge_method", "S256")
  use_refresh_tokens         = lookup(each.value, "use_refresh_tokens", false)
  web_origins                = lookup(each.value, "web_origins", [])
  display_name               = each.value.display_name
  user_vimaster              = data.github_user.current.id

  manage_oauth_url_actions_secret = lookup(each.value, "manage_oauth_url_actions_secret", true)
}

module "nodejs" {
  for_each = local.nodejs
  source   = "./modules/nodejs"
  providers = {
    github = github
  }

  repository_name = module.general[each.key].repository_name
  port            = each.value
  user_vimaster   = data.github_user.current.id
}

locals {
  repo_topics = {
    for repo_key in distinct(concat(
      keys(merge(local.subdomains, local.oauth_clients)),
      keys(local.nodejs)
    )) :
    repo_key => distinct(concat(
      contains(keys(merge(local.subdomains, local.oauth_clients)), repo_key) ? module.subdomain[repo_key].topics : [],
      contains(keys(local.nodejs), repo_key) ? module.nodejs[repo_key].topics : [],
    ))
  }
}

resource "github_repository_topics" "repo_topics" {
  for_each   = local.repo_topics
  repository = module.general[each.key].repository_name
  topics     = each.value
}

resource "uptimekuma_monitor_http" "http_monitor" {
  for_each = {
    for key, value in local.subdomains : replace(key, "-", ".") => value
    if lookup(value, "skip_uptime_check", false) == false
  }
  domain_expiry_notification = true
  name                       = "${each.key}.mahn.ke - HTTPS [TF]"
  url                        = "https://${each.key}.mahn.ke${lookup(each.value, "uptime_path", "")}"
  interval                   = 30
  max_retries                = lookup(each.value, "uptime_max_retries", 5)
  retry_interval             = lookup(each.value, "uptime_retry_interval", 30)
  timeout                    = 24
  notification_ids           = [1]
  expiry_notification        = true
}

module "highscores_console_oauth" {
  source = "./modules/console_oauth"
  providers = {
    github   = github
    keycloak = keycloak
  }

  keycloak_realm_id = data.keycloak_realm.sso_by_vincent_mahn_ke.id
  repository_name   = module.general["highscores-hackertours-by-vincent"].repository_name
  # The race's announce server and the tour ratings accept the same console service accounts: they get their client ids (no secrets).
  client_id_repository_names = [
    module.general["multiplayer-hackertours-by-vincent"].repository_name,
    module.general["ratings-hackertours-by-vincent"].repository_name,
  ]
}

output "highscores_console_credentials" {
  description = "Copy the matching console credentials into its private config.ini; never publish this output."
  value       = module.highscores_console_oauth.credentials
  sensitive   = true
}

# reports.by.vincent.mahn.ke reads workouts from wger (fitness.by.vincent.mahn.ke) via wger's own
# OIDC provider ("Connect wger"); fitness-by-vincent registers the client on deploy.
module "wger_oauth_reports" {
  source = "./modules/wger_oauth"
  providers = {
    github = github
  }

  wger_repository_name   = module.general["fitness-by-vincent"].repository_name
  client_repository_name = module.general["reports-by-vincent"].repository_name
  client_id              = "reports-by-vincent"
  client_name            = "Data Dashboard (reports)"
  redirect_uris = [
    "https://reports.by.vincent.mahn.ke/wger/callback",
    # Local development of reports-by-vincent (docker-compose.local.yml)
    "http://localhost:8082/wger/callback",
  ]
}

output "wger_oauth_reports_credentials" {
  description = "WGER_OAUTH_CLIENT_ID/SECRET for local reports development; never publish this output."
  value       = module.wger_oauth_reports.client_credentials
  sensitive   = true
}
