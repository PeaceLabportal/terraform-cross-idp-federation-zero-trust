terraform {
  required_version = ">= 1.9, < 2.0"

  required_providers {
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.0"
    }
    okta = {
      source  = "okta/okta"
      version = "~> 8.0"
    }
  }

  # Partial backend configuration: no environment-specific values or secrets
  # live in code. Supply them at init time, e.g.
  #   terraform init -backend-config=backend.hcl
  # See backend.hcl.example. State contains sensitive identity metadata, so
  # the storage account must be private, versioned, and access-logged.
  backend "azurerm" {}
}
