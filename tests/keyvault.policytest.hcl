policytest {
  targets = ["keyvault.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "azurerm_key_vault" "module_defaults" {
  attrs = {
    rbac_authorization_enabled    = true
    purge_protection_enabled      = true
    soft_delete_retention_days    = 90
    public_network_access_enabled = true
    network_acls                  = [{ default_action = "Deny" }]
  }
}

# Public network access off needs no network rules.
resource "azurerm_key_vault" "public_access_disabled" {
  attrs = {
    rbac_authorization_enabled    = true
    purge_protection_enabled      = true
    soft_delete_retention_days    = 90
    public_network_access_enabled = false
    network_acls                  = []
  }
}

resource "azurerm_key_vault" "access_policies" {
  expect_failure = true
  attrs = {
    rbac_authorization_enabled    = false
    purge_protection_enabled      = true
    soft_delete_retention_days    = 90
    public_network_access_enabled = true
    network_acls                  = [{ default_action = "Deny" }]
  }
}

resource "azurerm_key_vault" "purge_protection_off" {
  expect_failure = true
  attrs = {
    rbac_authorization_enabled    = true
    purge_protection_enabled      = false
    soft_delete_retention_days    = 90
    public_network_access_enabled = true
    network_acls                  = [{ default_action = "Deny" }]
  }
}

# Azure leaves purge protection off when nobody asks for it.
resource "azurerm_key_vault" "purge_protection_left_out" {
  expect_failure = true
  attrs = {
    rbac_authorization_enabled    = true
    purge_protection_enabled      = null
    soft_delete_retention_days    = 90
    public_network_access_enabled = true
    network_acls                  = [{ default_action = "Deny" }]
  }
}

resource "azurerm_key_vault" "soft_delete_kept_a_week" {
  expect_failure = true
  attrs = {
    rbac_authorization_enabled    = true
    purge_protection_enabled      = true
    soft_delete_retention_days    = 7
    public_network_access_enabled = true
    network_acls                  = [{ default_action = "Deny" }]
  }
}

resource "azurerm_key_vault" "open_to_every_network" {
  expect_failure = true
  attrs = {
    rbac_authorization_enabled    = true
    purge_protection_enabled      = true
    soft_delete_retention_days    = 90
    public_network_access_enabled = true
    network_acls                  = [{ default_action = "Allow" }]
  }
}

resource "azurerm_key_vault" "no_network_acls" {
  expect_failure = true
  attrs = {
    rbac_authorization_enabled    = true
    purge_protection_enabled      = true
    soft_delete_retention_days    = 90
    public_network_access_enabled = true
    network_acls                  = []
  }
}
