output "oidc_app_id" {
  description = "Okta application ID of the portal OIDC web app."
  value       = okta_app_oauth.portal.id
}

output "oidc_client_id" {
  description = "OAuth client ID of the portal OIDC web app (not a secret)."
  value       = okta_app_oauth.portal.client_id
}

output "saml_app_id" {
  description = "Okta application ID of the SAML app representing Entra ID enterprise SSO."
  value       = okta_app_saml.entra_sso.id
}

output "saml_metadata_url" {
  description = "Okta SAML metadata URL for the Entra SSO app."
  value       = okta_app_saml.entra_sso.metadata_url
}

output "signon_policy_id" {
  description = "ID of the app sign-on (authentication) policy requiring phishing-resistant 2FA."
  value       = okta_app_signon_policy.portal.id
}

output "entra_inbound_idp_id" {
  description = "ID of the optional Entra ID inbound SAML IdP, or null when disabled."
  value       = var.enable_entra_inbound_federation ? okta_idp_saml.entra[0].id : null
}
