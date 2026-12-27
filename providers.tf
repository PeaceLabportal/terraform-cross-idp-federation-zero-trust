# Provider authentication comes from the environment / workload identity,
# never from variables committed to this repo.
#
# Entra ID (azuread): use OIDC workload identity federation in CI
# (ARM_USE_OIDC=true, ARM_CLIENT_ID, ARM_TENANT_ID, ARM_SUBSCRIPTION_ID) or
# `az login` locally (ARM_USE_CLI). No client secret is required or accepted
# by this configuration.
provider "azuread" {}

# Okta: an OAuth 2.0 service app using private_key_jwt is preferred over a
# long-lived SSWS API token. Configure via environment:
#   OKTA_ORG_NAME, OKTA_BASE_URL (e.g. okta.com / oktapreview.com),
#   OKTA_API_CLIENT_ID, OKTA_API_PRIVATE_KEY_ID,
#   OKTA_API_PRIVATE_KEY (PEM contents, injected from a secret store),
#   OKTA_API_SCOPES (comma-separated, least privilege, e.g.
#   "okta.apps.manage,okta.policies.manage,okta.idps.manage")
# The private key itself must never be written to a .tfvars file or commit.
provider "okta" {
  org_name = var.okta_org_name
  base_url = var.okta_base_url
}
