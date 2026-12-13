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

# Terraform AzureRM API Management Config

An API Management gateway's working configuration in one call: APIs (with their policies,
imported definitions, product links, and diagnostics), products (with their policies), backends,
named values, loggers, and subscriptions, all keyed by readable names that cross-reference each
other. The second layer of the estate's MCP gateway architecture, and the consolidation of six
former single-resource wrapper modules into one surface that composes.

[![CI](https://github.com/libre-devops/terraform-azurerm-api-management-config/actions/workflows/ci.yml/badge.svg)](https://github.com/libre-devops/terraform-azurerm-api-management-config/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/libre-devops/terraform-azurerm-api-management-config?sort=semver&label=release)](https://github.com/libre-devops/terraform-azurerm-api-management-config/releases/latest)
[![Terraform Registry](https://img.shields.io/badge/registry-libre--devops-7B42BC?logo=terraform&logoColor=white)](https://registry.terraform.io/namespaces/libre-devops)
[![License](https://img.shields.io/github/license/libre-devops/terraform-azurerm-api-management-config)](./LICENSE)

---

## How the pieces reference each other

The instance arrives as its resource id (`api_management_id`; name and resource group parse from
it). Everything else is a map keyed by a readable name, and the maps point at each other by key,
never by constructed id: an API's `products` list joins products, its `diagnostic.logger_key`
names a logger, a subscription's `product_key` or `api_key` scopes it, and a backend's
credentials can reference a named value as `{{its-key}}` so secrets stay server-side. The keys
are plan-known, so the cross-links never trip the for_each unknown-key trap.

## Defaults that lean secure

- APIs default to `https` only and `subscription_required = true`: an anonymous API is a choice,
  never a default.
- Subscriptions default to `state = active` (a Terraform-managed subscription should work on
  apply, not sit in an approval queue) and `allow_tracing = false` (traces expose backend
  internals; enable deliberately, briefly).
- Backend TLS validation stays on; a Key Vault-sourced named value is secret whether you said so
  or not.

## Notes worth knowing

- Policies attach at API and product scope via `policy_xml_content` (inline, `templatefile`
  friendly) or `policy_xml_link`. Operation-level policies and operations themselves are out of
  scope on purpose: import an OpenAPI definition and the operations come with it.
- The `subscription_primary_keys` output is sensitive; it is what a client presents in
  `Ocp-Apim-Subscription-Key`.
- Loggers take Application Insights (connection string, or `identity_client_id` for keyless) or
  Event Hub; an API opts into telemetry with its `diagnostic` object.

## Upgrading from 4.x

Version 5 of this module requires azurerm `>= 5.0.0, < 6.0.0`. azurerm 5 changed none of the API
Management resources this module manages (loggers, named values, backends, APIs and their
policies and diagnostics, products and their policies and API links, subscriptions), so the inputs
are the same and a 4.x call works unchanged. The instance itself comes from the api-management
module, which moves to azurerm 5 in its own 5.0.0.

azurerm 5 also registers no resource providers by default. The subscription needs
`Microsoft.ApiManagement` registered; list it in the provider's `resource_providers_to_register`, as
the examples do.

## Security scan exceptions

CI runs a trivy config scan that gates on HIGH and CRITICAL findings. Waivers live in
`.trivyignore.yaml`, and every waiver is recorded here. There are currently none.

| ID | Where | Justification |
| --- | --- | --- |
