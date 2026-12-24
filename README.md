<!--
  Keep the title and badges OUTSIDE the centered <div>: the Terraform Registry's markdown renderer
  does not parse markdown inside an HTML block, so a # heading or [![badge]] in the div renders as
  literal text on the registry. Only the logo (HTML) goes in the div.
-->
<div align="center">
  <a href="https://libredevops.org">
    <picture>
      <source media="(prefers-color-scheme: dark)" srcset="https://libredevops.org/assets/libre-devops-white.png">
      <img alt="Libre DevOps" src="https://libredevops.org/assets/libre-devops-black.png" width="300">
    </picture>
  </a>
</div>

# Terraform Azure Key Vault

Key vaults with secure defaults: RBAC authorization, purge protection, and deny-by-default network ACLs.

[![CI](https://github.com/libre-devops/terraform-azurerm-keyvault/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-keyvault/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-keyvault?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-keyvault/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-keyvault)](./LICENSE)

---

## Overview

Key vaults keyed by name, secure by default: **RBAC authorization** (assign roles, not access
policies), **purge protection** on, a **90 day soft-delete** window, and a **deny-by-default network
ACL** (public endpoint reachable only from allow-listed IPs/subnets, with Azure services allowed to
bypass). `tenant_id` defaults to the caller's tenant. Legacy `access_policies` are supported when you
set `rbac_authorization_enabled = false`; set `public_network_access_enabled = false` and add a private
endpoint for full isolation. Perimeter/observability compose via the `diagnostic-settings` (ship vault
logs to Log Analytics) and `network-security-perimeter` modules. The resource group is passed by id.

Every argument and block of `azurerm_key_vault` can be set through an input; nothing is left out.
Certificate contacts are not part of the vault in azurerm 5: set them with the separate
`azurerm_key_vault_certificate_contacts` resource.

**Timeouts:** each vault entry takes `timeouts` (`create`, `read`, `update`, `delete`, for example
`"45m"`). Every key is optional with no default, so the provider's own default applies unless you
set one.

> Purge protection prevents deleting a vault for the soft-delete retention period. It defaults **on**;
> set it to `false` for disposable/test vaults (as the examples do) so they can be torn down.

## Usage

```hcl
module "keyvault" {
  source  = "libre-devops/keyvault/azurerm"
  version = "~> 5.0"

  resource_group_id = module.rg.ids["rg-ldo-uks-prd-001"]
  location          = "uksouth"
  tags              = module.tags.tags

  key_vaults = {
    "kv-ldo-uks-prd-001" = {
      network_acls = {
        default_action = "Deny"
        ip_rules       = ["203.0.113.0/24"]
      }
    }
  }
}
```

## Upgrading from 4.x

Version 5 of this module requires azurerm `>= 5.0.0, < 6.0.0`. No input is renamed or removed, so a
4.x call works unchanged: there is nothing a caller must change.

azurerm 5 removed `enable_rbac_authorization` and the inline `contact` block from
`azurerm_key_vault`, and made `rbac_authorization_enabled` required. The 4.x module already took
`rbac_authorization_enabled` and never exposed `contact`, so the inputs stay as they were. The
default for `rbac_authorization_enabled` stays `true` (RBAC authorization), and the module always
passes it, so azurerm's new requirement is met without a caller setting it; an explicit `null` also
means `true`. Vaults that relied on the inline `contact` block need the separate
`azurerm_key_vault_certificate_contacts` resource.

The module now checks `network_acls.bypass` against the values azurerm accepts (`AzureServices` or
`None`); azurerm rejected anything else already, so no working 4.x call is affected. The one new
input is optional: `key_vaults[*].timeouts`.

azurerm 5 also registers no resource providers by default. The subscription needs
`Microsoft.KeyVault` registered; list it in the provider's `resource_providers_to_register`, as the
examples do.

## Examples

- [`examples/minimal`](./examples/minimal) - a single vault with the secure defaults.
- [`examples/complete`](./examples/complete) - two vaults (one RBAC with a network allow-list, disk
  encryption and timeouts, one using legacy access policies), with both vaults' logs shipped to a Log
  Analytics workspace via the `diagnostic-settings` module.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `rbac_authorization_on` | `azurerm_key_vault` | Set `rbac_authorization_enabled` to true, because with access policies a Contributor can give themselves access to the secrets. Ignore this for a vault that still needs `access_policy`. |
| `purge_protection_on` | `azurerm_key_vault` | Set `purge_protection_enabled` to true, so that nobody can destroy a deleted vault or secret for good before the retention period ends. Ignore this for a test vault you mean to throw away. |
| `soft_delete_kept_90_days` | `azurerm_key_vault` | Set `soft_delete_retention_days` to 90, so that a deleted vault or secret can be recovered for as long as Azure allows. Ignore this for a test vault, or for an existing vault, where Azure does not let you change it. |
| `network_denied_by_default` | `azurerm_key_vault` | Set `default_action` to Deny in `network_acls`, or set `public_network_access_enabled` to false, so that the vault cannot be reached from every network. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Developing

Local work needs **PowerShell 7+** and **[`just`](https://github.com/casey/just)**, because the recipes
wrap the [LibreDevOpsHelpers](https://www.powershellgallery.com/packages/LibreDevOpsHelpers)
PowerShell module (the same engine the `libre-devops/terraform-azure` action runs in CI). Install
just with `brew install just`, or `uv tool add rust-just` then `uv run just <recipe>`.

Run `just` to list recipes: `just update-ldo-pwsh` (install or force-update LibreDevOpsHelpers from
PSGallery), `just validate`, `just scan` (Trivy only), `just pwsh-analyze` (PSScriptAnalyzer only),
`just schema-coverage` (every provider argument and block exposed; needs uv), `just plan`,
`just apply`, `just destroy`, `just e2e`, `just test`, `just policy` (the Terraform policies and
their tests; needs tfpolicy), and `just docs` (the plan/apply/destroy recipes mirror the action,
including the storage firewall dance; `just e2e` applies an example then always destroys it,
defaulting to `minimal`, so nothing is left running). Releasing is also `just`:
`just increment-release [patch|minor|major]` bumps, tags, and publishes a GitHub release, and the
Terraform Registry picks up the tag.

## Security scan exceptions

This module is scanned with [Trivy](https://github.com/aquasecurity/trivy); HIGH and CRITICAL
findings fail the build. Any waiver is a deliberate, reviewed decision, never a way to quiet a
finding that should be fixed. Waivers live in [`.trivyignore.yaml`](./.trivyignore.yaml) (the
machine-applied source of truth, passed to Trivy with `--ignorefile`) and are mirrored in the table
below so the reason is auditable.

| Trivy ID | Resource | Finding | Justification |
|----------|----------|---------|---------------|
| AVD-AZU-0016 | Example vaults (`examples/*/main.tf`) | Purge protection not enabled | The examples disable purge protection so the disposable test vaults can be torn down. The module defaults purge protection to **on**; real vaults keep it. |

To add an exception: add an entry to `.trivyignore.yaml` (`id`, optional `paths` to scope it, and a
`statement` recording why), then add a matching row here. Where the finding is out of this module's
scope, point the justification at the Libre DevOps module that does address it (for example the
private-endpoint module). Both the file and this table are reviewed in the pull request.

## Reference

The Requirements, Providers, Inputs, Outputs, and Resources below are generated by `terraform-docs`.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | >= 5.0.0, < 6.0.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_key_vault.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/key_vault) | resource |
| [azurerm_client_config.current](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/data-sources/client_config) | data source |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_key_vaults"></a> [key\_vaults](#input\_key\_vaults) | Key vaults to create, keyed by vault name. Secure defaults: RBAC authorization on (assign roles<br/>rather than access policies), purge protection on, a 90 day soft-delete window, and a deny-by-default<br/>network ACL (public endpoint reachable only from allow-listed IPs/subnets, Azure services bypass).<br/><br/>Set rbac\_authorization\_enabled = false to use legacy access\_policies. Set public\_network\_access\_enabled<br/>= false and add a private endpoint separately for full isolation. NOTE: purge protection prevents<br/>deletion for the soft-delete retention period, so disposable/test vaults should set it to false.<br/><br/>rbac\_authorization\_enabled is required by azurerm 5; it defaults to true here, and null also<br/>means true. network\_acls.bypass takes AzureServices (the default) or None, and default\_action<br/>takes Allow or Deny.<br/><br/>timeouts sets the vault's create, read, update and delete timeouts (for example "45m"). Each key<br/>left unset uses the provider's default. | <pre>map(object({<br/>    sku_name                        = optional(string, "standard")<br/>    rbac_authorization_enabled      = optional(bool, true)<br/>    purge_protection_enabled        = optional(bool, true)<br/>    soft_delete_retention_days      = optional(number, 90)<br/>    public_network_access_enabled   = optional(bool, true)<br/>    enabled_for_deployment          = optional(bool, false)<br/>    enabled_for_disk_encryption     = optional(bool, false)<br/>    enabled_for_template_deployment = optional(bool, false)<br/><br/>    network_acls = optional(object({<br/>      default_action             = optional(string, "Deny")<br/>      bypass                     = optional(string, "AzureServices")<br/>      ip_rules                   = optional(list(string), [])<br/>      virtual_network_subnet_ids = optional(list(string), [])<br/>    }), {})<br/><br/>    access_policies = optional(list(object({<br/>      object_id               = string<br/>      tenant_id               = optional(string)<br/>      application_id          = optional(string)<br/>      key_permissions         = optional(list(string), [])<br/>      secret_permissions      = optional(list(string), [])<br/>      certificate_permissions = optional(list(string), [])<br/>      storage_permissions     = optional(list(string), [])<br/>    })), [])<br/><br/>    timeouts = optional(object({<br/>      create = optional(string)<br/>      read   = optional(string)<br/>      update = optional(string)<br/>      delete = optional(string)<br/>    }), {})<br/>  }))</pre> | `{}` | no |
| <a name="input_location"></a> [location](#input\_location) | Azure region for the key vaults. | `string` | n/a | yes |
| <a name="input_resource_group_id"></a> [resource\_group\_id](#input\_resource\_group\_id) | Resource id of the resource group to create the key vaults in. The name and subscription are parsed from it (pass the rg module's ids output). | `string` | n/a | yes |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags to apply to the key vaults. | `map(string)` | `{}` | no |
| <a name="input_tenant_id"></a> [tenant\_id](#input\_tenant\_id) | Azure AD tenant id for the vaults. Defaults to the caller's tenant. | `string` | `null` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_ids"></a> [ids](#output\_ids) | Map of key vault name to its resource id. |
| <a name="output_ids_zipmap"></a> [ids\_zipmap](#output\_ids\_zipmap) | Map of key vault name to a { name, id } object, for passing where both are needed together. |
| <a name="output_names"></a> [names](#output\_names) | The key vault names. |
| <a name="output_resource_group_name"></a> [resource\_group\_name](#output\_resource\_group\_name) | Resource group name parsed from resource\_group\_id. |
| <a name="output_subscription_id"></a> [subscription\_id](#output\_subscription\_id) | Subscription id parsed from resource\_group\_id. |
| <a name="output_tags"></a> [tags](#output\_tags) | The tags applied to the key vaults. |
| <a name="output_tenant_id"></a> [tenant\_id](#output\_tenant\_id) | The tenant id the vaults are in. |
| <a name="output_vault_uris"></a> [vault\_uris](#output\_vault\_uris) | Map of key vault name to its data-plane URI. |
<!-- END_TF_DOCS -->
