output "entra_portal_client_id" {
  description = "Client (application) ID of the portal app registration in Entra ID."
  value       = module.entra.portal_client_id
}

output "entra_portal_service_principal_object_id" {
  description = "Object ID of the portal enterprise application (service principal) in Entra ID."
  value       = module.entra.portal_service_principal_object_id
}

output "entra_break_glass_group_object_id" {
  description = "Object ID of the break-glass exclusion group (membership managed outside Terraform)."
  value       = module.entra.break_glass_group_object_id
}

output "entra_named_location_id" {
  description = "Bare GUID of the trusted office named location."
  value       = module.entra.named_location_id
}

output "entra_authentication_strength_policy_id" {
  description = "Bare GUID of the phishing-resistant authentication strength policy."
  value       = module.entra.authentication_strength_policy_id
}

output "entra_conditional_access_policy_ids" {
  description = "Map of Conditional Access policy name to policy object ID."
  value       = module.entra.conditional_access_policy_ids
}

output "okta_oidc_app_id" {
  description = "Okta application ID of the portal OIDC web app."
  value       = module.okta.oidc_app_id
}

output "okta_oidc_client_id" {
  description = "OAuth client ID of the portal OIDC web app in Okta (not a secret)."
  value       = module.okta.oidc_client_id
}

output "okta_saml_app_id" {
  description = "Okta application ID of the SAML app representing Entra ID enterprise SSO."
  value       = module.okta.saml_app_id
}

output "okta_saml_metadata_url" {
  description = "Okta SAML metadata URL for the Entra SSO app; feed this to the SP trust configuration."
  value       = module.okta.saml_metadata_url
}

output "okta_signon_policy_id" {
  description = "ID of the Okta app sign-on (authentication) policy requiring phishing-resistant 2FA."
  value       = module.okta.signon_policy_id
}

output "okta_entra_inbound_idp_id" {
  description = "ID of the optional Entra ID inbound SAML IdP in Okta, or null when disabled (the default)."
  value       = module.okta.entra_inbound_idp_id
}
