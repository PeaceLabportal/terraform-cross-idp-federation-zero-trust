# Cross-IdP federation & zero-trust policy, split by identity provider.
# The same sample workforce portal is registered in both tenants so the
# OIDC and SAML trust patterns can be compared side by side.

module "entra" {
  source = "./modules/entra-federation-policy"

  name_prefix                     = var.name_prefix
  portal_display_name             = var.portal_display_name
  portal_redirect_uris            = var.portal_redirect_uris
  conditional_access_state        = var.conditional_access_state
  trusted_office_ip_ranges        = var.trusted_office_ip_ranges
  enable_device_compliance_policy = var.enable_device_compliance_policy
  break_glass_group_display_name  = var.break_glass_group_display_name
}

module "okta" {
  source = "./modules/okta-federation-policy"

  portal_label                     = var.portal_display_name
  portal_redirect_uris             = var.portal_redirect_uris
  portal_post_logout_redirect_uris = var.portal_post_logout_redirect_uris
  groups_claim_filter              = var.portal_groups_claim_filter
  re_authentication_frequency      = var.okta_re_authentication_frequency

  entra_saml_sso_url  = var.entra_saml_sso_url
  entra_saml_audience = var.entra_saml_audience

  enable_entra_inbound_federation = var.enable_entra_inbound_federation
  entra_idp_issuer                = var.entra_idp_issuer
  entra_idp_sso_url               = var.entra_idp_sso_url
  entra_idp_signing_cert_kid      = var.entra_idp_signing_cert_kid
  entra_idp_status                = var.entra_idp_status
}
