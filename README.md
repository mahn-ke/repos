# Repos

Sets up all repositories for this GitHub organization.

## Removing a service

Removing a service from `infrastructure/services.tf` deletes its repository when the deploy applies.
`.github/workflows/decommission-removed-services.yml` then runs
`Remove-OrphanedServices.ps1` (in `mahn-ke/.github`) on hetzner2. It archives the service's
NGINX vhost, PEM files, validation folder and runner checkout to `C:\decommissioned\<date>`,
cancels its certificate renewal, reloads NGINX if `nginx -t` passes and removes its containers.
Volumes stay; storage-management's prune workflow deletes unused volumes after approval. An item
only counts as orphaned if GitHub answers 404 for its repository, and more than 5 orphaned
services in one run stop it. A weekly run (Mondays) only reports; run it by hand with `apply` to
clean up without a deploy.

## wger OAuth client for reports

`infrastructure/services.tf` (module `wger_oauth_reports`, `infrastructure/modules/wger_oauth`) lets
reports.by.vincent.mahn.ke read workouts from wger through wger's own OAuth2/OIDC provider. There is no
wger Terraform provider, so Terraform only generates and distributes the credentials (`hashicorp/tls`,
`hashicorp/random`):

- `mahn-ke/fitness-by-vincent` gets `IDP_OIDC_PRIVATE_KEY`, the provider's RSA signing key, and
  `WGER_OIDC_CLIENTS`, a JSON client list. Its `oidc_setup` service registers the clients on deploy.
- `mahn-ke/reports-by-vincent` gets `WGER_OAUTH_CLIENT_ID` and `WGER_OAUTH_CLIENT_SECRET`.

Apply Terraform first, then deploy fitness-by-vincent, then reports-by-vincent. For local development:

```sh
terraform -chdir=infrastructure output -json wger_oauth_reports_credentials
```

Replacing `tls_private_key.idp_signing` invalidates every token wger has issued, so clients have to
connect again.

## Wazuh

`infrastructure/services.tf` registers `wazuh.by.vincent.mahn.ke` (uptime check
`/app/login`) for `mahn-ke/wazuh-by-vincent`, the Wazuh manager, indexer and
dashboard. Its `renovate.json` groups the `wazuh/*` images and does not automerge
them: manager, indexer and dashboard must stay on one version, and agents must not be
newer than the manager.

## Hackertours tour ratings

`infrastructure/services.tf` registers `ratings.hackertours.by.vincent.mahn.ke`
(HTTP health check `/healthz`, Node.js host port `3023`): the consoles send the
guests' tour ratings (and drawings) there, for the team; it has no public read API.
It accepts the console service accounts of the high scores (below):
`mahn-ke/ratings-hackertours-by-vincent` receives the Actions secrets `OAUTH_URL`
and `OAUTH_CONSOLE_{3DS,XBOX,SWITCH,GBA}_CLIENT_ID`, never the client secrets.

## Hackertours race announce server

`infrastructure/services.tf` registers `multiplayer.hackertours.by.vincent.mahn.ke`
(HTTP health check `/healthz`, Node.js host port `3022`): the directory of the
Hackertours race, where the consoles of an event announce the addresses their race
socket can be reached at. It accepts the console service accounts of the high
scores (below): `mahn-ke/multiplayer-hackertours-by-vincent` receives the Actions
secrets `OAUTH_URL` and `OAUTH_CONSOLE_{3DS,XBOX,SWITCH,GBA}_CLIENT_ID`, never the
client secrets.

## Hackertours high scores

`infrastructure/services.tf` registers `highscores.hackertours.by.vincent.mahn.ke`
(HTTP health check `/healthz`, Node.js host port `3020`). Applying Terraform creates
`mahn-ke/highscores-hackertours-by-vincent`, its standard generated scaffolding,
and four independent confidential Keycloak service-account clients:
`highscores-hackertours-3ds`, `highscores-hackertours-xbox`,
`highscores-hackertours-switch` and `highscores-hackertours-gba` (the GBA's link
server, which races for the GBA). Interactive and
password grants are disabled; access tokens last one hour. Existing interactive
OAuth clients are unchanged.

The new repository receives Actions secrets `OAUTH_URL`,
`OAUTH_CONSOLE_3DS_CLIENT_ID`, `OAUTH_CONSOLE_3DS_CLIENT_SECRET`,
`OAUTH_CONSOLE_XBOX_CLIENT_ID`, `OAUTH_CONSOLE_XBOX_CLIENT_SECRET`,
`OAUTH_CONSOLE_SWITCH_CLIENT_ID`, and `OAUTH_CONSOLE_SWITCH_CLIENT_SECRET`.
Only the issuer and client IDs are passed into the backend container; the console
secrets belong in private console `config.ini` files, never Git. After applying,
retrieve them locally with:

```sh
terraform -chdir=infrastructure output -json highscores_console_credentials
```

This output and Terraform state contain sensitive credentials. Do not paste them
into issues or logs. GitHub Actions secrets cannot be read back. Console binaries
and configuration are extractable: these credentials attribute submissions to a
platform, not a trusted human, and do not provide anti-cheat protection. No realm
or administrative roles are granted to either service account.
