# Entra ID side: portal app registration + claims mapping, break-glass
# exclusion group, trusted named location, phishing-resistant authentication
# strength, and report-only-by-default Conditional Access policies.

# ---------------------------------------------------------------------------
# Sample workforce portal: app registration + enterprise application
# ---------------------------------------------------------------------------

resource "azuread_application" "portal" {
  display_name     = var.portal_display_name
  sign_in_audience = "AzureADMyOrg"
  description      = "Sample workforce portal used to demonstrate OIDC federation and Conditional Access as code. Placeholder values only."

  # Emit security-group memberships in the groups claim. The app must still
  # handle group overage (hasGroups / _claim_sources) for users in many
  # groups; app roles below are the preferred authorization signal.
  group_membership_claims = ["SecurityGroup"]

  web {
    redirect_uris = var.portal_redirect_uris

    # Authorization code flow only: implicit grant stays off.
    implicit_grant {
      access_token_issuance_enabled = false
      id_token_issuance_enabled     = false
    }
  }

  api {
    requested_access_token_version = 2
    # Required so the claims mapping policy below may emit custom claims.
    mapped_claims_enabled = true
  }

  # App roles are the stable authorization contract with the application.
  # IDs are fixed UUIDs in code so role assignments never churn.
  app_role {
    id                   = "3f6b8f2e-7a1c-4d5e-9b02-1c4e5f6a7b01"
    value                = "Portal.Reader"
    display_name         = "Portal Reader"
    description          = "Read-only access to the workforce portal."
    allowed_member_types = ["User"]
    enabled              = true
  }

  app_role {
    id                   = "3f6b8f2e-7a1c-4d5e-9b02-1c4e5f6a7b02"
    value                = "Portal.Admin"
    display_name         = "Portal Administrator"
    description          = "Administrative access to the workforce portal. Assign sparingly and review regularly."
    allowed_member_types = ["User"]
    enabled              = true
  }

  optional_claims {
    id_token {
      name = "email"
    }

    access_token {
      name                  = "groups"
      additional_properties = ["cloud_displayname"]
    }
  }
}

resource "azuread_service_principal" "portal" {
  client_id = azuread_application.portal.client_id

  # Users/groups must be explicitly assigned an app role before they can
  # sign in to the portal (least privilege; no tenant-wide birthright here).
  app_role_assignment_required = true
}

# ---------------------------------------------------------------------------
# Claims mapping: surface HR attributes the portal authorizes on
# ---------------------------------------------------------------------------

resource "azuread_claims_mapping_policy" "portal" {
  display_name = "${var.name_prefix}-portal-claims"

  # Definition is the Microsoft Graph claimsMappingPolicy JSON document.
  # IncludeBasicClaimSet keeps the standard claims; the schema below adds
  # department and employee ID under stable, app-friendly claim names.
  definition = [jsonencode({
    ClaimsMappingPolicy = {
      Version              = 1
      IncludeBasicClaimSet = "true"
      ClaimsSchema = [
        {
          Source        = "user"
          ID            = "department"
          JwtClaimType  = "department"
          SamlClaimType = "http://schemas.microsoft.com/ws/2008/06/identity/claims/department"
        },
        {
          Source        = "user"
          ID            = "employeeid"
          JwtClaimType  = "employee_id"
          SamlClaimType = "http://schemas.microsoft.com/ws/2008/06/identity/claims/employeeid"
        },
      ]
    }
  })]
}

resource "azuread_service_principal_claims_mapping_policy_assignment" "portal" {
  claims_mapping_policy_id = azuread_claims_mapping_policy.portal.id
  # Provider resource ID (/servicePrincipals/<guid>), per provider docs;
  # object_id is the bare GUID used for app-role/CA references elsewhere.
  service_principal_id = azuread_service_principal.portal.id
}

# ---------------------------------------------------------------------------
# Break-glass exclusion group
# ---------------------------------------------------------------------------
# Membership is deliberately NOT managed by Terraform: no `members` argument
# and no azuread_group_member resources. Break-glass accounts are emergency
# credentials; their membership changes should be rare, manual, dual-approved,
# and alarmed — not a side effect of a routine terraform apply.
# Expected contents (managed out of band, see README): two cloud-only
# break-glass accounts with FIDO2 security keys, excluded from every
# Conditional Access policy below, with sign-in alerting.

resource "azuread_group" "break_glass" {
  display_name            = var.break_glass_group_display_name
  description             = "Emergency-access accounts excluded from Conditional Access. Membership managed manually under dual control; do not add routine admin accounts."
  security_enabled        = true
  prevent_duplicate_names = true
}

# ---------------------------------------------------------------------------
# Trusted office named location
# ---------------------------------------------------------------------------

resource "azuread_named_location" "trusted_office" {
  display_name = "${var.name_prefix}-trusted-office"

  ip {
    ip_ranges = var.trusted_office_ip_ranges
    trusted   = true
  }
}

# Warn (do not fail) while the documentation-safe default range is still in
# place, so report-only plans work but nobody enforces policy against
# TEST-NET-3 by accident.
check "trusted_ranges_replaced" {
  assert {
    condition     = !contains(var.trusted_office_ip_ranges, "203.0.113.0/24")
    error_message = "trusted_office_ip_ranges still contains the documentation range 203.0.113.0/24 (TEST-NET-3). Replace it with real office egress CIDRs before enforcing Conditional Access."
  }
}

# ---------------------------------------------------------------------------
# Phishing-resistant authentication strength
# ---------------------------------------------------------------------------

resource "azuread_authentication_strength_policy" "phishing_resistant" {
  display_name = "${var.name_prefix}-phishing-resistant"
  description  = "Only phishing-resistant methods: FIDO2 security keys, Windows Hello for Business, and certificate-based authentication (multi-factor)."

  allowed_combinations = [
    "fido2",
    "windowsHelloForBusiness",
    "x509CertificateMultiFactor",
  ]
}

# ---------------------------------------------------------------------------
# Conditional Access policies (report-only by default via variable)
# ---------------------------------------------------------------------------
# Provider ID formats matter here:
# - azuread_named_location.id and azuread_authentication_strength_policy.id
#   are Graph resource paths (e.g. /identity/conditionalAccess/namedLocations/<guid>),
#   but Conditional Access conditions/grant controls expect the bare GUID.
#   basename() strips the path. (The resources also expose object_id, which
#   is the same GUID; basename(id) is used to make the conversion explicit.)
# - azuread_group.object_id is already a bare GUID and is used as-is.

locals {
  break_glass_group_id = azuread_group.break_glass.object_id
  named_location_id    = basename(azuread_named_location.trusted_office.id)
  auth_strength_id     = basename(azuread_authentication_strength_policy.phishing_resistant.id)
}

# CA001: phishing-resistant MFA for everyone, everywhere.
resource "azuread_conditional_access_policy" "require_phishing_resistant" {
  display_name = "CA001-Require-Phishing-Resistant-MFA-AllUsers"
  state        = var.conditional_access_state

  conditions {
    client_app_types = ["all"]

    applications {
      included_applications = ["All"]
    }

    users {
      included_users  = ["All"]
      excluded_groups = [local.break_glass_group_id]
    }
  }

  grant_controls {
    operator                          = "OR"
    authentication_strength_policy_id = local.auth_strength_id
  }
}

# CA002: block legacy authentication protocols that cannot do modern MFA.
resource "azuread_conditional_access_policy" "block_legacy_auth" {
  display_name = "CA002-Block-Legacy-Authentication"
  state        = var.conditional_access_state

  conditions {
    # exchangeActiveSync + other (IMAP/POP/SMTP AUTH etc.) are the legacy
    # client types; browser and modern desktop/mobile clients are unaffected.
    client_app_types = ["exchangeActiveSync", "other"]

    applications {
      included_applications = ["All"]
    }

    users {
      included_users  = ["All"]
      excluded_groups = [local.break_glass_group_id]
    }
  }

  grant_controls {
    operator          = "OR"
    built_in_controls = ["block"]
  }
}

# CA003 (optional): outside the trusted office, require a compliant or
# hybrid-joined device. Needs Intune compliance / hybrid join signals to be
# meaningful; disable the flag if the tenant has neither.
resource "azuread_conditional_access_policy" "require_compliant_device" {
  count = var.enable_device_compliance_policy ? 1 : 0

  display_name = "CA003-Require-Compliant-Device-Outside-Trusted-Location"
  state        = var.conditional_access_state

  conditions {
    client_app_types = ["all"]

    applications {
      included_applications = ["All"]
    }

    users {
      included_users  = ["All"]
      excluded_groups = [local.break_glass_group_id]
    }

    locations {
      included_locations = ["All"]
      excluded_locations = [local.named_location_id]
    }
  }

  grant_controls {
    operator = "OR"
    # domainJoinedDevice = Microsoft Entra hybrid-joined device.
    built_in_controls = ["compliantDevice", "domainJoinedDevice"]
  }
}
