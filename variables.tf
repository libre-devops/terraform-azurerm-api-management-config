variable "api_management_id" {
  description = "Resource id of the API Management instance to configure; the instance name and resource group parse from it, per the estate's pass-ids principle."
  type        = string
}

variable "apis" {
  description = <<DESC
APIs on the instance, keyed by API name. display_name defaults to the key, protocols to https,
and subscription_required to true (anonymous APIs are a choice, never a default). Definitions
arrive through import (an OpenAPI/Swagger/WSDL document, inline or by link); policy_xml_content
or policy_xml_link attaches the API-scope policy; operation_policies attaches policies to
operations the import created, keyed by operation id; products lists product keys from var.products
to link.

diagnostic wires the API to a logger: logger_key names a logger from var.loggers, or logger_id
takes a logger's resource id (set exactly one). Use logger_id for the built-in Azure Monitor
logger, which every instance has and azurerm cannot create:
"<api_management_id>/loggers/azuremonitor" with identifier = "azuremonitor". metrics_enabled sends
custom metrics (emit-metric, llm-emit-token-metric) to Application Insights and applies only to
the applicationinsights identifier. frontend_request, frontend_response, backend_request and
backend_response log headers and up to 8192 body bytes; leave them unset for no body logging (the
default, and the cheaper and safer choice: bodies can carry secrets and personal data).
DESC
  type = map(object({
    revision              = optional(string, "1")
    display_name          = optional(string)
    path                  = optional(string)
    protocols             = optional(list(string), ["https"])
    api_type              = optional(string, "http")
    service_url           = optional(string)
    description           = optional(string)
    subscription_required = optional(bool, true)
    terms_of_service_url  = optional(string)
    version               = optional(string)
    version_set_id        = optional(string)
    version_description   = optional(string)
    revision_description  = optional(string)
    source_api_id         = optional(string)

    subscription_key_parameter_names = optional(object({
      header = string
      query  = string
    }))

    contact = optional(object({
      email = optional(string)
      name  = optional(string)
      url   = optional(string)
    }))

    license = optional(object({
      name = optional(string)
      url  = optional(string)
    }))

    oauth2_authorization = optional(object({
      authorization_server_name = string
      scope                     = optional(string)
    }))

    openid_authentication = optional(object({
      openid_provider_name         = string
      bearer_token_sending_methods = optional(list(string))
    }))

    import = optional(object({
      content_format = string
      content_value  = string
      wsdl_selector = optional(object({
        service_name  = string
        endpoint_name = string
      }))
    }))

    policy_xml_content = optional(string)
    policy_xml_link    = optional(string)

    operation_policies = optional(map(object({
      xml_content = optional(string)
      xml_link    = optional(string)
    })), {})

    products = optional(list(string), [])

    diagnostic = optional(object({
      logger_key                = optional(string)
      logger_id                 = optional(string)
      identifier                = optional(string, "applicationinsights")
      sampling_percentage       = optional(number, 100)
      verbosity                 = optional(string, "information")
      log_client_ip             = optional(bool, true)
      always_log_errors         = optional(bool, true)
      http_correlation_protocol = optional(string, "W3C")
      operation_name_format     = optional(string, "Name")
      metrics_enabled           = optional(bool, false)

      frontend_request = optional(object({
        body_bytes     = optional(number)
        headers_to_log = optional(list(string))
        data_masking = optional(object({
          headers = optional(list(object({
            mode  = string
            value = string
          })), [])
          query_params = optional(list(object({
            mode  = string
            value = string
          })), [])
        }))
      }))
      frontend_response = optional(object({
        body_bytes     = optional(number)
        headers_to_log = optional(list(string))
        data_masking = optional(object({
          headers = optional(list(object({
            mode  = string
            value = string
          })), [])
          query_params = optional(list(object({
            mode  = string
            value = string
          })), [])
        }))
      }))
      backend_request = optional(object({
        body_bytes     = optional(number)
        headers_to_log = optional(list(string))
        data_masking = optional(object({
          headers = optional(list(object({
            mode  = string
            value = string
          })), [])
          query_params = optional(list(object({
            mode  = string
            value = string
          })), [])
        }))
      }))
      backend_response = optional(object({
        body_bytes     = optional(number)
        headers_to_log = optional(list(string))
        data_masking = optional(object({
          headers = optional(list(object({
            mode  = string
            value = string
          })), [])
          query_params = optional(list(object({
            mode  = string
            value = string
          })), [])
        }))
      }))
    }))
  }))
  default = {}

  validation {
    condition = alltrue([
      for api in values(var.apis) : !(api.policy_xml_content != null && api.policy_xml_link != null)
    ])
    error_message = "An API sets policy_xml_content or policy_xml_link, not both."
  }

  validation {
    condition = alltrue(flatten([
      for api in values(var.apis) : [
        for op in values(api.operation_policies) : (op.xml_content == null) != (op.xml_link == null)
      ]
    ]))
    error_message = "Every operation policy sets exactly one of xml_content or xml_link."
  }

  validation {
    condition = alltrue([
      for api in values(var.apis) : api.diagnostic == null ? true : (api.diagnostic.logger_key == null) != (api.diagnostic.logger_id == null)
    ])
    error_message = "A diagnostic sets exactly one of logger_key (a logger from var.loggers) or logger_id (a logger's resource id, such as <api_management_id>/loggers/azuremonitor)."
  }

  validation {
    condition = alltrue([
      for api in values(var.apis) : try(api.diagnostic.logger_key, null) == null ? true : contains(keys(var.loggers), api.diagnostic.logger_key)
    ])
    error_message = "A diagnostic's logger_key must be a key in var.loggers."
  }

  validation {
    condition = alltrue([
      for api in values(var.apis) : api.diagnostic == null ? true : contains(["applicationinsights", "azuremonitor"], api.diagnostic.identifier)
    ])
    error_message = "A diagnostic's identifier must be applicationinsights or azuremonitor."
  }

  validation {
    condition = alltrue([
      for api in values(var.apis) : api.diagnostic == null ? true : (!api.diagnostic.metrics_enabled || api.diagnostic.identifier == "applicationinsights")
    ])
    error_message = "metrics_enabled applies only to the applicationinsights identifier: custom metrics go to Application Insights."
  }

  validation {
    condition = alltrue(flatten([
      for api in values(var.apis) : [
        for m in api.diagnostic == null ? [] : [api.diagnostic.frontend_request, api.diagnostic.frontend_response, api.diagnostic.backend_request, api.diagnostic.backend_response] :
        m == null ? true : (m.body_bytes == null ? true : m.body_bytes >= 0 && m.body_bytes <= 8192)
      ]
    ]))
    error_message = "A diagnostic's body_bytes must be between 0 and 8192, the most API Management logs."
  }

  validation {
    condition = alltrue(flatten([
      for api in values(var.apis) : [
        for m in api.diagnostic == null ? [] : [api.diagnostic.frontend_request, api.diagnostic.frontend_response, api.diagnostic.backend_request, api.diagnostic.backend_response] : [
          for d in m == null || try(m.data_masking, null) == null ? [] : concat(m.data_masking.headers, m.data_masking.query_params) : contains(["Mask", "Hide"], d.mode)
        ]
      ]
    ]))
    error_message = "A data_masking entry's mode must be Mask or Hide."
  }
}

variable "backends" {
  description = "Backends, keyed by name: the targets policies route to with set-backend-service. Credentials can inject headers or query parameters (a named value reference like {{my-secret}} keeps the secret server-side), and tls validation stays on unless self-signed backends force it off."
  type = map(object({
    url         = string
    protocol    = optional(string, "http")
    description = optional(string)
    resource_id = optional(string)
    title       = optional(string)

    credentials = optional(object({
      certificate = optional(list(string))
      header      = optional(map(string))
      query       = optional(map(string))
      authorization = optional(object({
        scheme    = optional(string)
        parameter = optional(string)
      }))
    }))

    proxy = optional(object({
      url      = string
      username = optional(string)
      password = optional(string)
    }))

    tls = optional(object({
      validate_certificate_chain = optional(bool, true)
      validate_certificate_name  = optional(bool, true)
    }), {})

    circuit_breaker_rule = optional(object({
      name                       = string
      trip_duration              = string
      accept_retry_after_enabled = optional(bool, false)
      failure_condition = object({
        interval_duration = string
        count             = optional(number)
        percentage        = optional(number)
        error_reasons     = optional(list(string))
        status_code_ranges = optional(list(object({
          min = number
          max = number
        })), [])
      })
    }))
  }))
  default = {}
}

variable "global_policy" {
  description = "The instance-wide (All APIs) policy: exactly one of xml_content (inline, templatefile friendly) or xml_link. Null leaves the global policy alone. Removing it from the configuration resets the global policy to the service default."
  type = object({
    xml_content = optional(string)
    xml_link    = optional(string)
  })
  default = null

  validation {
    condition     = var.global_policy == null ? true : (var.global_policy.xml_content == null) != (var.global_policy.xml_link == null)
    error_message = "global_policy sets exactly one of xml_content or xml_link."
  }
}

variable "loggers" {
  description = "Loggers, keyed by name: Application Insights (connection string, or identity_client_id for keyless) or Event Hub sinks that APIs reference by key in their diagnostic."
  type = map(object({
    description = optional(string)
    buffered    = optional(bool, true)
    resource_id = optional(string)

    application_insights = optional(object({
      connection_string   = optional(string)
      instrumentation_key = optional(string)
      identity_client_id  = optional(string)
    }))

    eventhub = optional(object({
      name                             = string
      connection_string                = optional(string)
      endpoint_uri                     = optional(string)
      user_assigned_identity_client_id = optional(string)
    }))
  }))
  default = {}

  validation {
    condition = alltrue([
      for l in values(var.loggers) :
      length([for v in [l.application_insights, l.eventhub] : v if v != null]) == 1
    ])
    error_message = "Every logger sets exactly one of application_insights or eventhub."
  }
}

variable "named_values" {
  description = "Named values, keyed by name: the {{placeholders}} policies reference. Exactly one of value or value_from_key_vault per entry; a Key Vault value is implicitly secret."
  type = map(object({
    display_name = optional(string)
    value        = optional(string)
    secret       = optional(bool, false)
    tags         = optional(list(string))

    value_from_key_vault = optional(object({
      secret_id          = string
      identity_client_id = optional(string)
    }))
  }))
  default = {}

  validation {
    condition = alltrue([
      for nv in values(var.named_values) :
      length([for v in [nv.value, nv.value_from_key_vault] : v if v != null]) == 1
    ])
    error_message = "Every named value sets exactly one of value or value_from_key_vault."
  }
}

variable "policy_fragments" {
  description = "Policy fragments, keyed by fragment name: reusable policy XML that any policy pulls in with <include-fragment fragment-id=\"name\" />. value is the fragment XML (inline, or file() / templatefile()); format is xml (the default) or rawxml. Fragments are created before, and destroyed after, every policy in this module."
  type = map(object({
    value       = string
    description = optional(string)
    format      = optional(string, "xml")
  }))
  default = {}

  validation {
    condition     = alltrue([for f in values(var.policy_fragments) : contains(["xml", "rawxml"], f.format)])
    error_message = "A policy fragment's format must be xml or rawxml."
  }
}

variable "products" {
  description = "Products, keyed by product id. display_name defaults to the key, published to true, and subscription_required to true. APIs join a product from the API side (apis[*].products)."
  type = map(object({
    display_name          = optional(string)
    description           = optional(string)
    terms                 = optional(string)
    published             = optional(bool, true)
    approval_required     = optional(bool, false)
    subscription_required = optional(bool, true)
    subscriptions_limit   = optional(number)

    policy_xml_content = optional(string)
    policy_xml_link    = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for p in values(var.products) : !(p.approval_required && !p.subscription_required)
    ])
    error_message = "approval_required needs subscription_required."
  }
}

variable "subscriptions" {
  description = "Subscriptions, keyed by a stable logical name. Scope by product_key or api_key (keys into var.products / var.apis), or neither for an all-APIs subscription. state defaults to active (a Terraform-managed subscription should work on apply, not sit in an approval queue) and allow_tracing to false (traces expose backend internals; turn it on deliberately, briefly)."
  type = map(object({
    display_name    = optional(string)
    product_key     = optional(string)
    api_key         = optional(string)
    state           = optional(string, "active")
    allow_tracing   = optional(bool, false)
    subscription_id = optional(string)
    user_id         = optional(string)
    primary_key     = optional(string)
    secondary_key   = optional(string)
  }))
  default = {}

  validation {
    condition = alltrue([
      for s in values(var.subscriptions) : !(s.product_key != null && s.api_key != null)
    ])
    error_message = "A subscription scopes to a product_key or an api_key, not both."
  }
}
