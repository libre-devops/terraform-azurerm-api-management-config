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
operation policies, imported definitions, product links, and diagnostics), products (with their
policies), the global policy, policy fragments, backends, named values, loggers, and
subscriptions, all keyed by readable names that cross-reference each other. The second layer of
the estate's MCP gateway architecture, and the consolidation of six former single-resource wrapper
modules into one surface that composes.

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

- Policies attach at every scope: the instance (`global_policy`), an API
  (`apis[*].policy_xml_content` or `policy_xml_link`), an operation (`apis[*].operation_policies`,
  keyed by the operation id the imported definition gave it) and a product. Inline XML is
  `templatefile` friendly. Shared XML goes in `policy_fragments` and is pulled in with
  `<include-fragment fragment-id="name" />`. Operations themselves are out of scope on purpose:
  import an OpenAPI definition and the operations come with it.
- API Management checks a policy's references (named values, `set-backend-service` backends,
  `log-to-eventhub` loggers, fragments) when the policy is saved, and refuses to delete anything a
  policy still uses. Every policy and fragment here is created after, and destroyed before, the
  named values, backends, loggers and fragments in the same call.
- Removing `global_policy` from the configuration resets the instance's global policy to the
  service default.
- The `subscription_primary_keys` output is sensitive; it is what a client presents in
  `Ocp-Apim-Subscription-Key`.
- Loggers take Application Insights (connection string, or `identity_client_id` for keyless:
  `"SystemAssigned"` or a user-assigned identity's client id, with Monitoring Metrics Publisher on
  the component) or Event Hub. An API opts into telemetry with its `diagnostic` object, which
  names a logger from `loggers` by `logger_key` or any logger by `logger_id`. The built-in Azure
  Monitor logger, which azurerm cannot create, is `"${api_management_id}/loggers/azuremonitor"`
  with `identifier = "azuremonitor"`; it sends gateway logs to whatever diagnostic setting the
  instance has (see the diagnostic-settings module).
- `metrics_enabled` on an Application Insights diagnostic is what lets `emit-metric` and
  `llm-emit-token-metric` reach Application Insights. It is off by default: custom metrics are
  billed by Azure Monitor per sample ingested.
- Header and body logging (`frontend_request`, `frontend_response`, `backend_request`,
  `backend_response`, up to 8192 bytes each, with `data_masking`) is off unless set. Bodies can
  carry secrets and personal data, add ingestion cost, and Microsoft measures a throughput cost
  for heavy logging.

## Upgrading from 4.x

Version 5 of this module requires azurerm `>= 5.0.0, < 6.0.0`. azurerm 5 changed none of the API
Management resources this module manages (loggers, named values, backends, APIs and their
policies and diagnostics, products and their policies and API links, subscriptions), so the inputs
are the same and a 4.x call works unchanged. The instance itself comes from the api-management
module, which moves to azurerm 5 in its own 5.0.0.

azurerm 5 also registers no resource providers by default. The subscription needs
`Microsoft.ApiManagement` registered; list it in the provider's `resource_providers_to_register`, as
the examples do.

## Terraform policy

[`policies`](./policies) holds [Terraform policies](https://developer.hashicorp.com/terraform/policy) for
the resources this module manages. In an HCP Terraform or Terraform Enterprise policy set they check
every plan, whichever module or resource block a resource comes from.

| Policy | Resource | What it asks for |
|--------|----------|------------------|
| `encrypted_protocols_only` | `azurerm_api_management_api` | Set protocols to https, or to wss for a WebSocket API, so that keys and data do not cross the network in clear text. |
| `api_needs_a_subscription_key` | `azurerm_api_management_api` | Set `subscription_required` to true, so that nobody calls the API without a key. Ignore this if a policy checks callers another way, such as with a token. |
| `product_needs_a_subscription_key` | `azurerm_api_management_product` | Set `subscription_required` to true, because an open product lets its APIs be called without a key, even those that ask for one. Ignore this if the product's own policy checks callers another way. |
| `backend_certificate_checked` | `azurerm_api_management_backend` | Set `validate_certificate_chain` and `validate_certificate_name` to true in tls, so that the gateway sends requests only to the real backend. Ignore this if the backend has a self-signed certificate. |
| `bodies_not_logged` | `azurerm_api_management_api_diagnostic` | Leave out `body_bytes`, or set it to 0, because request and response bodies can carry secrets and personal data. Ignore this if you log them on purpose and control who can read the logs. |

They warn and never stop a run, and the module works the same without them. To use them, copy the
folder at a release tag into the repository behind your policy set, and raise `enforcement_level` on
the ones that should stop a run. They need Terraform 1.17 or later. `just policy` checks them with
[`tfpolicy`](https://developer.hashicorp.com/terraform/policy/install), and the
[Terraform policy standards](https://libredevops.org/docs/documents/terraform-policy-standards) say how
they are written.

## Security scan exceptions

CI runs a trivy config scan that gates on HIGH and CRITICAL findings. Waivers live in
`.trivyignore.yaml`, and every waiver is recorded here. There are currently none.

| ID | Where | Justification |
| --- | --- | --- |
