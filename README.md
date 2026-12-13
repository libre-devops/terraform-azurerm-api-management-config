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

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
| ---- | ------- |
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.17.0, < 2.0.0 |
| <a name="requirement_azurerm"></a> [azurerm](#requirement\_azurerm) | >= 5.0.0, < 6.0.0 |

## Providers

| Name | Version |
| ---- | ------- |
| <a name="provider_azurerm"></a> [azurerm](#provider\_azurerm) | 5.16.0 |

## Modules

No modules.

## Resources

| Name | Type |
| ---- | ---- |
| [azurerm_api_management_api.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_api) | resource |
| [azurerm_api_management_api_diagnostic.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_api_diagnostic) | resource |
| [azurerm_api_management_api_policy.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_api_policy) | resource |
| [azurerm_api_management_backend.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_backend) | resource |
| [azurerm_api_management_logger.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_logger) | resource |
| [azurerm_api_management_named_value.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_named_value) | resource |
| [azurerm_api_management_product.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_product) | resource |
| [azurerm_api_management_product_api.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_product_api) | resource |
| [azurerm_api_management_product_policy.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_product_policy) | resource |
| [azurerm_api_management_subscription.this](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/api_management_subscription) | resource |

## Inputs

| Name | Description | Type | Default | Required |
| ---- | ----------- | ---- | ------- | :------: |
| <a name="input_api_management_id"></a> [api\_management\_id](#input\_api\_management\_id) | Resource id of the API Management instance to configure; the instance name and resource group parse from it, per the estate's pass-ids principle. | `string` | n/a | yes |
| <a name="input_apis"></a> [apis](#input\_apis) | APIs on the instance, keyed by API name. display\_name defaults to the key, protocols to https,<br/>and subscription\_required to true (anonymous APIs are a choice, never a default). Definitions<br/>arrive through import (an OpenAPI/Swagger/WSDL document, inline or by link); policy\_xml\_content<br/>or policy\_xml\_link attaches the API-scope policy; products lists product keys from var.products<br/>to link; diagnostic wires the API to a logger from var.loggers by key. | <pre>map(object({<br/>    revision              = optional(string, "1")<br/>    display_name          = optional(string)<br/>    path                  = optional(string)<br/>    protocols             = optional(list(string), ["https"])<br/>    api_type              = optional(string, "http")<br/>    service_url           = optional(string)<br/>    description           = optional(string)<br/>    subscription_required = optional(bool, true)<br/>    terms_of_service_url  = optional(string)<br/>    version               = optional(string)<br/>    version_set_id        = optional(string)<br/>    version_description   = optional(string)<br/>    revision_description  = optional(string)<br/>    source_api_id         = optional(string)<br/><br/>    subscription_key_parameter_names = optional(object({<br/>      header = string<br/>      query  = string<br/>    }))<br/><br/>    contact = optional(object({<br/>      email = optional(string)<br/>      name  = optional(string)<br/>      url   = optional(string)<br/>    }))<br/><br/>    license = optional(object({<br/>      name = optional(string)<br/>      url  = optional(string)<br/>    }))<br/><br/>    oauth2_authorization = optional(object({<br/>      authorization_server_name = string<br/>      scope                     = optional(string)<br/>    }))<br/><br/>    openid_authentication = optional(object({<br/>      openid_provider_name         = string<br/>      bearer_token_sending_methods = optional(list(string))<br/>    }))<br/><br/>    import = optional(object({<br/>      content_format = string<br/>      content_value  = string<br/>      wsdl_selector = optional(object({<br/>        service_name  = string<br/>        endpoint_name = string<br/>      }))<br/>    }))<br/><br/>    policy_xml_content = optional(string)<br/>    policy_xml_link    = optional(string)<br/><br/>    products = optional(list(string), [])<br/><br/>    diagnostic = optional(object({<br/>      logger_key                = string<br/>      identifier                = optional(string, "applicationinsights")<br/>      sampling_percentage       = optional(number, 100)<br/>      verbosity                 = optional(string, "information")<br/>      log_client_ip             = optional(bool, true)<br/>      always_log_errors         = optional(bool, true)<br/>      http_correlation_protocol = optional(string, "W3C")<br/>      operation_name_format     = optional(string, "Name")<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_backends"></a> [backends](#input\_backends) | Backends, keyed by name: the targets policies route to with set-backend-service. Credentials can inject headers or query parameters (a named value reference like {{my-secret}} keeps the secret server-side), and tls validation stays on unless self-signed backends force it off. | <pre>map(object({<br/>    url         = string<br/>    protocol    = optional(string, "http")<br/>    description = optional(string)<br/>    resource_id = optional(string)<br/>    title       = optional(string)<br/><br/>    credentials = optional(object({<br/>      certificate = optional(list(string))<br/>      header      = optional(map(string))<br/>      query       = optional(map(string))<br/>      authorization = optional(object({<br/>        scheme    = optional(string)<br/>        parameter = optional(string)<br/>      }))<br/>    }))<br/><br/>    proxy = optional(object({<br/>      url      = string<br/>      username = optional(string)<br/>      password = optional(string)<br/>    }))<br/><br/>    tls = optional(object({<br/>      validate_certificate_chain = optional(bool, true)<br/>      validate_certificate_name  = optional(bool, true)<br/>    }), {})<br/><br/>    circuit_breaker_rule = optional(object({<br/>      name                       = string<br/>      trip_duration              = string<br/>      accept_retry_after_enabled = optional(bool, false)<br/>      failure_condition = object({<br/>        interval_duration = string<br/>        count             = optional(number)<br/>        percentage        = optional(number)<br/>        error_reasons     = optional(list(string))<br/>        status_code_ranges = optional(list(object({<br/>          min = number<br/>          max = number<br/>        })), [])<br/>      })<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_loggers"></a> [loggers](#input\_loggers) | Loggers, keyed by name: Application Insights (connection string, or identity\_client\_id for keyless) or Event Hub sinks that APIs reference by key in their diagnostic. | <pre>map(object({<br/>    description = optional(string)<br/>    buffered    = optional(bool, true)<br/>    resource_id = optional(string)<br/><br/>    application_insights = optional(object({<br/>      connection_string   = optional(string)<br/>      instrumentation_key = optional(string)<br/>      identity_client_id  = optional(string)<br/>    }))<br/><br/>    eventhub = optional(object({<br/>      name                             = string<br/>      connection_string                = optional(string)<br/>      endpoint_uri                     = optional(string)<br/>      user_assigned_identity_client_id = optional(string)<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_named_values"></a> [named\_values](#input\_named\_values) | Named values, keyed by name: the {{placeholders}} policies reference. Exactly one of value or value\_from\_key\_vault per entry; a Key Vault value is implicitly secret. | <pre>map(object({<br/>    display_name = optional(string)<br/>    value        = optional(string)<br/>    secret       = optional(bool, false)<br/>    tags         = optional(list(string))<br/><br/>    value_from_key_vault = optional(object({<br/>      secret_id          = string<br/>      identity_client_id = optional(string)<br/>    }))<br/>  }))</pre> | `{}` | no |
| <a name="input_products"></a> [products](#input\_products) | Products, keyed by product id. display\_name defaults to the key, published to true, and subscription\_required to true. APIs join a product from the API side (apis[*].products). | <pre>map(object({<br/>    display_name          = optional(string)<br/>    description           = optional(string)<br/>    terms                 = optional(string)<br/>    published             = optional(bool, true)<br/>    approval_required     = optional(bool, false)<br/>    subscription_required = optional(bool, true)<br/>    subscriptions_limit   = optional(number)<br/><br/>    policy_xml_content = optional(string)<br/>    policy_xml_link    = optional(string)<br/>  }))</pre> | `{}` | no |
| <a name="input_subscriptions"></a> [subscriptions](#input\_subscriptions) | Subscriptions, keyed by a stable logical name. Scope by product\_key or api\_key (keys into var.products / var.apis), or neither for an all-APIs subscription. state defaults to active (a Terraform-managed subscription should work on apply, not sit in an approval queue) and allow\_tracing to false (traces expose backend internals; turn it on deliberately, briefly). | <pre>map(object({<br/>    display_name    = optional(string)<br/>    product_key     = optional(string)<br/>    api_key         = optional(string)<br/>    state           = optional(string, "active")<br/>    allow_tracing   = optional(bool, false)<br/>    subscription_id = optional(string)<br/>    user_id         = optional(string)<br/>    primary_key     = optional(string)<br/>    secondary_key   = optional(string)<br/>  }))</pre> | `{}` | no |

## Outputs

| Name | Description |
| ---- | ----------- |
| <a name="output_api_ids"></a> [api\_ids](#output\_api\_ids) | Map of API key to resource id. |
| <a name="output_api_ids_zipmap"></a> [api\_ids\_zipmap](#output\_api\_ids\_zipmap) | Map of API key to {name, id} for easy composition. |
| <a name="output_backend_ids"></a> [backend\_ids](#output\_backend\_ids) | Map of backend key to resource id. |
| <a name="output_logger_ids"></a> [logger\_ids](#output\_logger\_ids) | Map of logger key to resource id. |
| <a name="output_named_value_ids"></a> [named\_value\_ids](#output\_named\_value\_ids) | Map of named value key to resource id. |
| <a name="output_product_ids"></a> [product\_ids](#output\_product\_ids) | Map of product key to resource id. |
| <a name="output_subscription_ids"></a> [subscription\_ids](#output\_subscription\_ids) | Map of subscription key to resource id. |
| <a name="output_subscription_primary_keys"></a> [subscription\_primary\_keys](#output\_subscription\_primary\_keys) | Map of subscription key to its primary key; what a client presents in Ocp-Apim-Subscription-Key. |
<!-- END_TF_DOCS -->
