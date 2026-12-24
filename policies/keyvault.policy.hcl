# The secure defaults of this module's key vaults. In an HCP Terraform or Terraform Enterprise policy set they check
# every azurerm_key_vault in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_key_vault" "rbac_authorization_on" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.rbac_authorization_enabled == true
    error_message = "Set rbac_authorization_enabled to true, because with access policies a Contributor can give themselves access to the secrets. Ignore this for a vault that still needs access_policy."
  }
}

resource_policy "azurerm_key_vault" "purge_protection_on" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.purge_protection_enabled == true
    error_message = "Set purge_protection_enabled to true, so that nobody can destroy a deleted vault or secret for good before the retention period ends. Ignore this for a test vault you mean to throw away."
  }
}

resource_policy "azurerm_key_vault" "soft_delete_kept_90_days" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.soft_delete_retention_days == 90
    error_message = "Set soft_delete_retention_days to 90, so that a deleted vault or secret can be recovered for as long as Azure allows. Ignore this for a test vault, or for an existing vault, where Azure does not let you change it."
  }
}

resource_policy "azurerm_key_vault" "network_denied_by_default" {
  enforcement_level = "advisory"

  locals {
    public_access_off = attrs.public_network_access_enabled == false
    # Azure fills in network_acls when it is left out, so a new vault without it is judged after the apply.
    denied_by_acls = core::anytrue([for acls in attrs.network_acls : acls.default_action == "Deny"])
  }

  enforce {
    condition     = core::anytrue([local.public_access_off, local.denied_by_acls])
    error_message = "Set default_action to Deny in network_acls, or set public_network_access_enabled to false, so that the vault cannot be reached from every network."
  }
}
