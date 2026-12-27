variable "portal_label" {
  description = "Label of the sample workforce portal applications in Okta."
  type        = string
}

variable "portal_redirect_uris" {
  description = "HTTPS OAuth 2.0 authorization-code redirect URIs for the portal OIDC web app."
  type        = list(string)

  validation {
    condition     = length(var.portal_redirect_uris) > 0 && alltrue([for u in var.portal_redirect_uris : startswith(u, "https://")])
    error_message = "Every portal redirect URI must be a non-empty https:// URI."
  }
}

variable "portal_post_logout_redirect_uris" {
  description = "HTTPS post-logout redirect URIs for the portal OIDC web app."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for u in var.portal_post_logout_redirect_uris : startswith(u, "https://")])
    error_message = "Every post-logout redirect URI must be an https:// URI."
  }
}

variable "groups_claim_filter" {
  description = "Only Okta groups whose name starts with this prefix are emitted in the groups claim / SAML group attribute."
  type        = string
  default     = "portal-"
}

variable "re_authentication_frequency" {
  description = "ISO 8601 duration after which Okta requires re-authentication to the portal apps (e.g. PT12H; PT0S = every sign-in)."
  type        = string
  default     = "PT12H"

  validation {
    condition     = can(regex("^PT([0-9]+H)?([0-9]+M)?([0-9]+S)?$", var.re_authentication_frequency))
    error_message = "re_authentication_frequency must be an ISO 8601 duration such as PT12H, PT30M, or PT0S."
  }
}

variable "entra_saml_sso_url" {
  description = "Entra ID SAML SSO/ACS endpoint the Okta SAML app posts assertions to (recipient/destination default to this value)."
  type        = string

  validation {
    condition     = startswith(var.entra_saml_sso_url, "https://")
    error_message = "entra_saml_sso_url must be an https:// URL."
  }
}

variable "entra_saml_audience" {
  description = "SAML audience / SP entity ID for Entra ID (typically urn:federation:MicrosoftOnline)."
  type        = string
}

variable "enable_entra_inbound_federation" {
  description = "Create the optional Entra ID -> Okta inbound SAML IdP. Default false."
  type        = bool
  default     = false
}

variable "entra_idp_issuer" {
  description = "Entra ID SAML issuer/entity ID for inbound federation. Required only when inbound federation is enabled."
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
  description = "Okta key ID (kid) of the Entra ID signing certificate uploaded to Okta out of band. Required only when inbound federation is enabled; no certificate material in this repo."
  type        = string
  default     = ""
}

variable "entra_idp_status" {
  description = "Status of the inbound IdP when created; INACTIVE by default so it can be tested before use."
  type        = string
  default     = "INACTIVE"

  validation {
    condition     = contains(["ACTIVE", "INACTIVE"], var.entra_idp_status)
    error_message = "entra_idp_status must be ACTIVE or INACTIVE."
  }
}
