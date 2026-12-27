terraform {
  required_version = ">= 1.9, < 2.0"

  required_providers {
    okta = {
      source  = "okta/okta"
      version = "~> 8.0"
    }
  }
}
