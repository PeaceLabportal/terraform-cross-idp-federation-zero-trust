variable "name_prefix" {
  description = "Prefix applied to Entra ID object display names."
  type        = string
}

variable "portal_display_name" {
  description = "Display name of the sample workforce portal app registration."
  type        = string
}

variable "portal_redirect_uris" {
  description = "HTTPS authorization-code redirect URIs for the portal web app."
  type        = list(string)

  validation {
    condition     = length(var.portal_redirect_uris) > 0 && alltrue([for u in var.portal_redirect_uris : startswith(u, "https://")])
    error_message = "Every portal redirect URI must be a non-empty https:// URI."
  }
}

variable "conditional_access_state" {
  description = "State for all Conditional Access policies in this module."
  type        = string
  default     = "enabledForReportingButNotEnforced"

  validation {
    condition     = contains(["enabledForReportingButNotEnforced", "enabled", "disabled"], var.conditional_access_state)
    error_message = "conditional_access_state must be enabledForReportingButNotEnforced, enabled, or disabled."
  }
}

variable "trusted_office_ip_ranges" {
  description = "Trusted office egress CIDRs for the named location. Replace documentation ranges with real ranges before enforcing policy."
  type        = list(string)

  validation {
    condition = length(var.trusted_office_ip_ranges) > 0 && alltrue([
      for c in var.trusted_office_ip_ranges :
      can(cidrhost(c, 0)) && !contains(["0.0.0.0/0", "::/0"], c)
    ])
    error_message = "trusted_office_ip_ranges must be valid CIDRs and must not contain a default route (0.0.0.0/0 or ::/0)."
  }
}

variable "enable_device_compliance_policy" {
  description = "Create the policy requiring a compliant or hybrid-joined device outside the trusted office location."
  type        = bool
  default     = true
}

variable "break_glass_group_display_name" {
  description = "Display name of the break-glass exclusion security group. Membership is managed outside Terraform on purpose."
  type        = string
}
