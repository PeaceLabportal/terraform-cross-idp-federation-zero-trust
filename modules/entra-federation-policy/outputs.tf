output "portal_client_id" {
  description = "Client (application) ID of the portal app registration."
  value       = azuread_application.portal.client_id
}

output "portal_service_principal_object_id" {
  description = "Object ID of the portal service principal (enterprise application)."
  value       = azuread_service_principal.portal.object_id
}

output "break_glass_group_object_id" {
  description = "Object ID of the break-glass exclusion group."
  value       = azuread_group.break_glass.object_id
}

output "named_location_id" {
  description = "Bare GUID of the trusted office named location."
  value       = local.named_location_id
}

output "authentication_strength_policy_id" {
  description = "Bare GUID of the phishing-resistant authentication strength policy."
  value       = local.auth_strength_id
}

output "conditional_access_policy_ids" {
  description = "Map of Conditional Access policy display name to policy object ID."
  value = merge(
    {
      (azuread_conditional_access_policy.require_phishing_resistant.display_name) = azuread_conditional_access_policy.require_phishing_resistant.object_id
      (azuread_conditional_access_policy.block_legacy_auth.display_name)          = azuread_conditional_access_policy.block_legacy_auth.object_id
    },
    var.enable_device_compliance_policy ? {
      (azuread_conditional_access_policy.require_compliant_device[0].display_name) = azuread_conditional_access_policy.require_compliant_device[0].object_id
    } : {}
  )
}
