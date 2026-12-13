# Every service has its own Terraform state: the workspace named after its repository manages
# only that service, so a plan refreshes its ~20 resources instead of every service's (about
# 2,200 GitHub API calls per plan). The default workspace manages what spans services (shared.tf).
# tools/terraform-workspaces.mjs picks the workspaces a change has to plan.

locals {
  services = merge(local.generic, local.subdomains, local.oauth_clients, local.nodejs)

  # The service this workspace is named after; empty in the default workspace
  workspace_generic       = { for key, value in local.generic : key => value if key == terraform.workspace }
  workspace_subdomains    = { for key, value in local.subdomains : key => value if key == terraform.workspace }
  workspace_oauth_clients = { for key, value in local.oauth_clients : key => value if key == terraform.workspace }
  workspace_nodejs        = { for key, value in local.nodejs : key => value if key == terraform.workspace }

  # Everything in services.tf that configures one service: a service's workspace is planned when
  # its fingerprint changes (tools/terraform-workspaces.mjs)
  service_fingerprints = {
    for key in keys(local.services) : key => sha1(jsonencode({
      generic                = lookup(local.generic, key, null)
      subdomain              = lookup(local.subdomains, key, null)
      oauth_client           = lookup(local.oauth_clients, key, null)
      nodejs                 = lookup(local.nodejs, key, null)
      renovate_package_rules = lookup(local.renovate_package_rules, key, null)
    }))
  }
}

data "github_user" "current" {
  username = "ViMaSter"
}

module "general" {
  for_each = merge(local.workspace_generic, local.workspace_subdomains, local.workspace_oauth_clients, local.workspace_nodejs)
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
  for_each = merge(local.workspace_subdomains, local.workspace_oauth_clients)
  source   = "./modules/subdomain"
  providers = {
    github = github
  }

  repository_name = module.general[each.key].repository_name
  user_vimaster   = data.github_user.current.id
}

module "oauth_client" {
  for_each = local.workspace_oauth_clients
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
  for_each = local.workspace_nodejs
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
      keys(merge(local.workspace_subdomains, local.workspace_oauth_clients)),
      keys(local.workspace_nodejs)
    )) :
    repo_key => distinct(concat(
      contains(keys(merge(local.workspace_subdomains, local.workspace_oauth_clients)), repo_key) ? module.subdomain[repo_key].topics : [],
      contains(keys(local.workspace_nodejs), repo_key) ? module.nodejs[repo_key].topics : [],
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
    for key, value in local.workspace_subdomains : replace(key, "-", ".") => value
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

