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
      "cccbib" = {}
      "crop"   = {}
      "forecast" = {
        uptime_path = "/healthz"
      }
      "secrets"    = {}
      "rcon"       = {}
      "eurovision" = {}
      "prometheus" = {}
      "gdqreminder" = {
        uptime_path = "/metrics"
      }
      "multiworld" = {}
      # Not a website: a game server running natively on hetzner2
      "minecraft" = {
        skip_uptime_check = true
        # Repositories that get the server's RCON password (shared.tf)
        rcon_clients = ["rcon-by-vincent"]
      }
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
      "canarytokens" = {
        uptime_path = "/healthz"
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
      # Admin page (/admin) of the wallpaper schedule; both run wallpapers-by-vincent's image.
      "wallpapers" = {
        display_name = "Wallpapers"
        valid_redirect_urls = [
          # Local development (PORT=3010 APP_BASE_URL=http://localhost:3010)
          "http://localhost:3010/admin/callback"
        ]
      }
      "teamsbg" = {
        display_name = "Teams Background"
      }
      # Admin page (/admin) of the Minecraft allowlist
      "rcon" = {
        display_name = "Minecraft Allowlist"
        valid_redirect_urls = [
          # Local development (PORT=3016 APP_BASE_URL=http://localhost:3016)
          "http://localhost:3016/admin/callback"
        ]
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
