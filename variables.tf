variable "name_prefix" {
  description = "Prefix applied to Entra ID object display names so portfolio/demo objects are easy to find and remove."
  type        = string
  default     = "iam-portfolio"
}

# ---------------------------------------------------------------------------
# Sample workforce portal (registered in both IdPs)
# ---------------------------------------------------------------------------

variable "portal_display_name" {
  description = "Display name of the sample workforce portal application in Entra ID and Okta."
  type        = string
  default     = "Workforce Portal (sample)"
}

variable "portal_redirect_uris" {
  description = "HTTPS OAuth 2.0 authorization-code redirect URIs for the portal. Placeholders: replace with the real application URIs before applying."
  type        = list(string)
  default     = ["https://portal.example.com/auth/callback"]

  validation {
    condition     = length(var.portal_redirect_uris) > 0 && alltrue([for u in var.portal_redirect_uris : startswith(u, "https://")])
    error_message = "Every portal redirect URI must be a non-empty https:// URI."
  }
}

variable "portal_post_logout_redirect_uris" {
  description = "HTTPS post-logout redirect URIs for the portal in Okta. Placeholders: replace before applying."
  type        = list(string)
  default     = ["https://portal.example.com/"]

  validation {
    condition     = alltrue([for u in var.portal_post_logout_redirect_uris : startswith(u, "https://")])
    error_message = "Every post-logout redirect URI must be an https:// URI."
  }
}

variable "portal_groups_claim_filter" {
  description = "Okta groups-claim filter value: only groups whose name starts with this prefix are emitted in tokens/assertions (least-privilege claims)."
  type        = string
  default     = "portal-"
}

# ---------------------------------------------------------------------------
# Entra ID Conditional Access
# ---------------------------------------------------------------------------

variable "conditional_access_state" {
  description = "State for all Conditional Access policies. Defaults to report-only; enforce only after the safe-rollout steps in the README."
  type        = string
  default     = "enabledForReportingButNotEnforced"

  validation {
    condition     = contains(["enabledForReportingButNotEnforced", "enabled", "disabled"], var.conditional_access_state)
    error_message = "conditional_access_state must be enabledForReportingButNotEnforced, enabled, or disabled."
  }
}

variable "trusted_office_ip_ranges" {
  description = "Trusted office egress CIDRs for the named location. Default is the RFC 5737 documentation range 203.0.113.0/24 (TEST-NET-3) and MUST be replaced with real office ranges before enforcing policy."
  type        = list(string)
  default     = ["203.0.113.0/24"]

  validation {
    condition = length(var.trusted_office_ip_ranges) > 0 && alltrue([
      for c in var.trusted_office_ip_ranges :
      can(cidrhost(c, 0)) && !contains(["0.0.0.0/0", "::/0"], c)
    ])
    error_message = "trusted_office_ip_ranges must be valid CIDRs and must not contain a default route (0.0.0.0/0 or ::/0)."
  }
}

variable "enable_device_compliance_policy" {
  description = "Create the Conditional Access policy requiring a compliant or hybrid-joined device outside the trusted office location."
  type        = bool
  default     = true
}

variable "break_glass_group_display_name" {
  description = "Display name of the break-glass exclusion security group. Membership is intentionally NOT managed by Terraform (see README)."
  type        = string
  default     = "CA-BreakGlass-Exclusion"
}

# ---------------------------------------------------------------------------
# Okta
# ---------------------------------------------------------------------------

variable "okta_org_name" {
  description = "Okta org subdomain (the part before the base URL). Placeholder: replace with your dev org."
  type        = string
  default     = "example-dev"
}

variable "okta_base_url" {
  description = "Okta base URL suffix, e.g. okta.com, oktapreview.com, or okta-emea.com."
  type        = string
  default     = "oktapreview.com"
}

variable "okta_re_authentication_frequency" {
  description = "ISO 8601 duration after which Okta requires re-authentication to the portal apps (e.g. PT12H). PT0S means every sign-in."
  type        = string
  default     = "PT12H"

  validation {
    condition     = can(regex("^PT([0-9]+H)?([0-9]+M)?([0-9]+S)?$", var.okta_re_authentication_frequency))
    error_message = "okta_re_authentication_frequency must be an ISO 8601 duration such as PT12H, PT30M, or PT0S."
  }
}

# SAML app in Okta representing Entra ID enterprise SSO (Okta as IdP,
# Entra ID as SP). All values are placeholders for a sample tenant.
variable "entra_saml_sso_url" {
  description = "Entra ID SAML SSO/ACS endpoint the Okta SAML app posts assertions to. Placeholder: replace with your tenant's value."
  type        = string
  default     = "https://login.microsoftonline.com/00000000-0000-0000-0000-000000000000/saml2"

  validation {
    condition     = startswith(var.entra_saml_sso_url, "https://")
    error_message = "entra_saml_sso_url must be an https:// URL."
  }
}

variable "entra_saml_audience" {
  description = "SAML audience / SP entity ID for Entra ID (typically urn:federation:MicrosoftOnline). Placeholder: confirm for your tenant."
  type        = string
  default     = "urn:federation:MicrosoftOnline"
}

# Optional inbound federation: Entra ID as an external SAML IdP into Okta.
# Default OFF. The signing certificate is uploaded to Okta out of band;
# only its key ID (kid) is referenced here. No certificate material in repo.
variable "enable_entra_inbound_federation" {
  description = "Create the optional Entra ID -> Okta inbound SAML IdP. Default false; enable only after reviewing JIT/account-linking settings in the README."
  type        = bool
  default     = false
}

variable "entra_idp_issuer" {
  description = "Entra ID SAML issuer/entity ID for inbound federation (e.g. https://sts.windows.net/<tenant-id>/). Required only when inbound federation is enabled."
  type        = string
  default     = ""
}

variable "entra_idp_sso_url" {
  description = "Entra ID SAML SSO endpoint for inbound federation. Required only when inbound federation is enabled."
  type        = string
  default     = ""

  validation {
    condition     = var.entra_idp_sso_url == "" || startswith(var.entra_idp_sso_url, "https://")
    error_message = "entra_idp_sso_url must be empty or an https:// URL."
  }
}

variable "entra_idp_signing_cert_kid" {
  description = "Okta key ID (kid) of the Entra ID signing certificate previously uploaded to Okta out of band. Required only when inbound federation is enabled; never put certificate material in this repo."
  type        = string
  default     = ""
}

variable "entra_idp_status" {
  description = "Status of the inbound IdP when created. Defaults to INACTIVE so it can be reviewed/tested before anyone can sign in through it."
  type        = string
  default     = "INACTIVE"

  validation {
    condition     = contains(["ACTIVE", "INACTIVE"], var.entra_idp_status)
    error_message = "entra_idp_status must be ACTIVE or INACTIVE."
  }
}
