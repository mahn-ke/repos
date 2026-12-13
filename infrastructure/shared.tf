# What spans several services is managed in the default workspace. The repositories it writes to
# are managed in their own workspaces (workspaces.tf), so they are referenced by name.

locals {
  shared_workspace = terraform.workspace == "default" ? 1 : 0
}

module "highscores_console_oauth" {
  count  = local.shared_workspace
  source = "./modules/console_oauth"
  providers = {
    github   = github
    keycloak = keycloak
  }

  keycloak_realm_id = data.keycloak_realm.sso_by_vincent_mahn_ke.id
  repository_name   = "highscores-hackertours-by-vincent"
  # The race's announce server and the tour ratings accept the same console service accounts: they get their client ids (no secrets).
  client_id_repository_names = [
    "multiplayer-hackertours-by-vincent",
    "ratings-hackertours-by-vincent",
  ]
}

output "highscores_console_credentials" {
  description = "Copy the matching console credentials into its private config.ini; never publish this output."
  value       = one(module.highscores_console_oauth[*].credentials)
  sensitive   = true
}

# reports.by.vincent.mahn.ke reads workouts from wger (fitness.by.vincent.mahn.ke) via wger's own
# OIDC provider ("Connect wger"); fitness-by-vincent registers the client on deploy.
module "wger_oauth_reports" {
  count  = local.shared_workspace
  source = "./modules/wger_oauth"
  providers = {
    github = github
  }

  wger_repository_name   = "fitness-by-vincent"
  client_repository_name = "reports-by-vincent"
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
  value       = one(module.wger_oauth_reports[*].client_credentials)
  sensitive   = true
}
