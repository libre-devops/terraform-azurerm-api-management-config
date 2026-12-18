# The gateway's working configuration in one call: loggers, named values, backends, policy
# fragments, the global policy, APIs (with their policies, operation policies, product links, and
# diagnostics), products (with their policies), and subscriptions, all keyed by readable names that
# cross-reference each other (an API lists the product keys it joins; a subscription scopes by
# product or API key; a diagnostic names its logger). Everything targets the instance passed by id.
#
# Policies reference named values ({{key}}), backends (set-backend-service backend-id), loggers
# (log-to-eventhub logger-id) and fragments (include-fragment) by strings that Terraform's graph
# cannot see, and API Management checks those references when a policy is saved and refuses to
# delete anything a policy still references. So every policy and fragment declares the edges:
# created after what it may reference, destroyed before it.

resource "azurerm_api_management_logger" "this" {
  for_each = var.loggers

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  name        = each.key
  description = each.value.description
  buffered    = each.value.buffered
  resource_id = each.value.resource_id

  dynamic "application_insights" {
    for_each = each.value.application_insights != null ? [each.value.application_insights] : []
    content {
      connection_string   = application_insights.value.connection_string
      instrumentation_key = application_insights.value.instrumentation_key
      identity_client_id  = application_insights.value.identity_client_id
    }
  }

  dynamic "eventhub" {
    for_each = each.value.eventhub != null ? [each.value.eventhub] : []
    content {
      name                             = eventhub.value.name
      connection_string                = eventhub.value.connection_string
      endpoint_uri                     = eventhub.value.endpoint_uri
      user_assigned_identity_client_id = eventhub.value.user_assigned_identity_client_id
    }
  }

  # Named values are referenced by {{key}} strings that Terraform's graph cannot see, so the edge
  # is declared: consumers create after named values and, crucially, destroy before them (APIM
  # refuses to delete a named value something still references).
  depends_on = [azurerm_api_management_named_value.this]
}

resource "azurerm_api_management_named_value" "this" {
  for_each = var.named_values

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  name         = each.key
  display_name = coalesce(each.value.display_name, each.key)
  value        = each.value.value
  # A Key Vault-sourced value is a secret by definition; saying otherwise is refused by the API.
  secret = each.value.value_from_key_vault != null ? true : each.value.secret
  tags   = each.value.tags

  dynamic "value_from_key_vault" {
    for_each = each.value.value_from_key_vault != null ? [each.value.value_from_key_vault] : []
    content {
      secret_id          = value_from_key_vault.value.secret_id
      identity_client_id = value_from_key_vault.value.identity_client_id
    }
  }
}

resource "azurerm_api_management_backend" "this" {
  for_each = var.backends

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  name        = each.key
  url         = each.value.url
  protocol    = each.value.protocol
  description = each.value.description
  resource_id = each.value.resource_id
  title       = each.value.title

  dynamic "credentials" {
    for_each = each.value.credentials != null ? [each.value.credentials] : []
    content {
      certificate = credentials.value.certificate
      header      = credentials.value.header
      query       = credentials.value.query

      dynamic "authorization" {
        for_each = credentials.value.authorization != null ? [credentials.value.authorization] : []
        content {
          scheme    = authorization.value.scheme
          parameter = authorization.value.parameter
        }
      }
    }
  }

  dynamic "proxy" {
    for_each = each.value.proxy != null ? [each.value.proxy] : []
    content {
      url      = proxy.value.url
      username = proxy.value.username
      password = proxy.value.password
    }
  }

  tls {
    validate_certificate_chain = each.value.tls.validate_certificate_chain
    validate_certificate_name  = each.value.tls.validate_certificate_name
  }

  dynamic "circuit_breaker_rule" {
    for_each = each.value.circuit_breaker_rule != null ? [each.value.circuit_breaker_rule] : []
    content {
      name                       = circuit_breaker_rule.value.name
      trip_duration              = circuit_breaker_rule.value.trip_duration
      accept_retry_after_enabled = circuit_breaker_rule.value.accept_retry_after_enabled

      failure_condition {
        interval_duration = circuit_breaker_rule.value.failure_condition.interval_duration
        count             = circuit_breaker_rule.value.failure_condition.count
        percentage        = circuit_breaker_rule.value.failure_condition.percentage
        error_reasons     = circuit_breaker_rule.value.failure_condition.error_reasons

        dynamic "status_code_range" {
          for_each = circuit_breaker_rule.value.failure_condition.status_code_ranges
          content {
            min = status_code_range.value.min
            max = status_code_range.value.max
          }
        }
      }
    }
  }

  # Named values are referenced by {{key}} strings that Terraform's graph cannot see, so the edge
  # is declared: consumers create after named values and, crucially, destroy before them (APIM
  # refuses to delete a named value something still references).
  depends_on = [azurerm_api_management_named_value.this]
}

resource "azurerm_api_management_policy_fragment" "this" {
  for_each = var.policy_fragments

  api_management_id = var.api_management_id

  name        = each.key
  value       = each.value.value
  description = each.value.description
  format      = each.value.format

  # A fragment is policy XML too. See the note at the top of the file.
  depends_on = [
    azurerm_api_management_named_value.this,
    azurerm_api_management_backend.this,
    azurerm_api_management_logger.this,
  ]
}

resource "azurerm_api_management_policy" "this" {
  for_each = var.global_policy != null ? { global = var.global_policy } : {}

  api_management_id = var.api_management_id

  xml_content = each.value.xml_content
  xml_link    = each.value.xml_link

  # See the note at the top of the file.
  depends_on = [
    azurerm_api_management_named_value.this,
    azurerm_api_management_backend.this,
    azurerm_api_management_logger.this,
    azurerm_api_management_policy_fragment.this,
  ]
}

resource "azurerm_api_management_api" "this" {
  for_each = var.apis

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  name                  = each.key
  revision              = each.value.revision
  display_name          = coalesce(each.value.display_name, each.key)
  path                  = each.value.path
  protocols             = each.value.protocols
  api_type              = each.value.api_type
  service_url           = each.value.service_url
  description           = each.value.description
  subscription_required = each.value.subscription_required
  terms_of_service_url  = each.value.terms_of_service_url
  version               = each.value.version
  version_set_id        = each.value.version_set_id
  version_description   = each.value.version_description
  revision_description  = each.value.revision_description
  source_api_id         = each.value.source_api_id

  dynamic "subscription_key_parameter_names" {
    for_each = each.value.subscription_key_parameter_names != null ? [each.value.subscription_key_parameter_names] : []
    content {
      header = subscription_key_parameter_names.value.header
      query  = subscription_key_parameter_names.value.query
    }
  }

  dynamic "contact" {
    for_each = each.value.contact != null ? [each.value.contact] : []
    content {
      email = contact.value.email
      name  = contact.value.name
      url   = contact.value.url
    }
  }

  dynamic "license" {
    for_each = each.value.license != null ? [each.value.license] : []
    content {
      name = license.value.name
      url  = license.value.url
    }
  }

  dynamic "oauth2_authorization" {
    for_each = each.value.oauth2_authorization != null ? [each.value.oauth2_authorization] : []
    content {
      authorization_server_name = oauth2_authorization.value.authorization_server_name
      scope                     = oauth2_authorization.value.scope
    }
  }

  dynamic "openid_authentication" {
    for_each = each.value.openid_authentication != null ? [each.value.openid_authentication] : []
    content {
      openid_provider_name         = openid_authentication.value.openid_provider_name
      bearer_token_sending_methods = openid_authentication.value.bearer_token_sending_methods
    }
  }

  dynamic "import" {
    for_each = each.value.import != null ? [each.value.import] : []
    content {
      content_format = import.value.content_format
      content_value  = import.value.content_value

      dynamic "wsdl_selector" {
        for_each = import.value.wsdl_selector != null ? [import.value.wsdl_selector] : []
        content {
          service_name  = wsdl_selector.value.service_name
          endpoint_name = wsdl_selector.value.endpoint_name
        }
      }
    }
  }
}

resource "azurerm_api_management_api_policy" "this" {
  for_each = { for k, v in var.apis : k => v if v.policy_xml_content != null || v.policy_xml_link != null }

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  api_name    = azurerm_api_management_api.this[each.key].name
  xml_content = each.value.policy_xml_content
  xml_link    = each.value.policy_xml_link

  # See the note at the top of the file.
  depends_on = [
    azurerm_api_management_named_value.this,
    azurerm_api_management_backend.this,
    azurerm_api_management_logger.this,
    azurerm_api_management_policy_fragment.this,
  ]
}

resource "azurerm_api_management_api_operation_policy" "this" {
  for_each = local.operation_policies

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  api_name     = azurerm_api_management_api.this[each.value.api_key].name
  operation_id = each.value.operation_id
  xml_content  = each.value.xml_content
  xml_link     = each.value.xml_link

  # See the note at the top of the file.
  depends_on = [
    azurerm_api_management_named_value.this,
    azurerm_api_management_backend.this,
    azurerm_api_management_logger.this,
    azurerm_api_management_policy_fragment.this,
  ]
}

resource "azurerm_api_management_product" "this" {
  for_each = var.products

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  product_id            = each.key
  display_name          = coalesce(each.value.display_name, each.key)
  description           = each.value.description
  terms                 = each.value.terms
  published             = each.value.published
  approval_required     = each.value.approval_required
  subscription_required = each.value.subscription_required
  subscriptions_limit   = each.value.subscriptions_limit
}

resource "azurerm_api_management_product_policy" "this" {
  for_each = { for k, v in var.products : k => v if v.policy_xml_content != null || v.policy_xml_link != null }

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  product_id  = azurerm_api_management_product.this[each.key].product_id
  xml_content = each.value.policy_xml_content
  xml_link    = each.value.policy_xml_link

  # See the note at the top of the file.
  depends_on = [
    azurerm_api_management_named_value.this,
    azurerm_api_management_backend.this,
    azurerm_api_management_logger.this,
    azurerm_api_management_policy_fragment.this,
  ]
}

resource "azurerm_api_management_product_api" "this" {
  for_each = local.product_api_links

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  api_name   = azurerm_api_management_api.this[each.value.api_key].name
  product_id = azurerm_api_management_product.this[each.value.product_key].product_id
}

resource "azurerm_api_management_subscription" "this" {
  for_each = var.subscriptions

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  display_name    = coalesce(each.value.display_name, each.key)
  product_id      = each.value.product_key != null ? azurerm_api_management_product.this[each.value.product_key].id : null
  api_id          = each.value.api_key != null ? azurerm_api_management_api.this[each.value.api_key].id : null
  state           = each.value.state
  allow_tracing   = each.value.allow_tracing
  subscription_id = each.value.subscription_id
  user_id         = each.value.user_id
  primary_key     = each.value.primary_key
  secondary_key   = each.value.secondary_key
}

resource "azurerm_api_management_api_diagnostic" "this" {
  for_each = { for k, v in var.apis : k => v.diagnostic if v.diagnostic != null }

  resource_group_name = local.rg_name
  api_management_name = local.apim_name

  api_name   = azurerm_api_management_api.this[each.key].name
  identifier = each.value.identifier
  # A module logger by key, or any logger by id: the built-in azuremonitor logger exists on every
  # instance and cannot be created through azurerm.
  api_management_logger_id = each.value.logger_key != null ? azurerm_api_management_logger.this[each.value.logger_key].id : each.value.logger_id

  sampling_percentage       = each.value.sampling_percentage
  verbosity                 = each.value.verbosity
  log_client_ip             = each.value.log_client_ip
  always_log_errors         = each.value.always_log_errors
  http_correlation_protocol = each.value.http_correlation_protocol
  operation_name_format     = each.value.operation_name_format
  metrics_enabled           = each.value.metrics_enabled

  dynamic "frontend_request" {
    for_each = each.value.frontend_request != null ? [each.value.frontend_request] : []
    content {
      body_bytes     = frontend_request.value.body_bytes
      headers_to_log = frontend_request.value.headers_to_log

      dynamic "data_masking" {
        for_each = frontend_request.value.data_masking != null ? [frontend_request.value.data_masking] : []
        content {
          dynamic "headers" {
            for_each = data_masking.value.headers
            content {
              mode  = headers.value.mode
              value = headers.value.value
            }
          }

          dynamic "query_params" {
            for_each = data_masking.value.query_params
            content {
              mode  = query_params.value.mode
              value = query_params.value.value
            }
          }
        }
      }
    }
  }

  dynamic "frontend_response" {
    for_each = each.value.frontend_response != null ? [each.value.frontend_response] : []
    content {
      body_bytes     = frontend_response.value.body_bytes
      headers_to_log = frontend_response.value.headers_to_log

      dynamic "data_masking" {
        for_each = frontend_response.value.data_masking != null ? [frontend_response.value.data_masking] : []
        content {
          dynamic "headers" {
            for_each = data_masking.value.headers
            content {
              mode  = headers.value.mode
              value = headers.value.value
            }
          }

          dynamic "query_params" {
            for_each = data_masking.value.query_params
            content {
              mode  = query_params.value.mode
              value = query_params.value.value
            }
          }
        }
      }
    }
  }

  dynamic "backend_request" {
    for_each = each.value.backend_request != null ? [each.value.backend_request] : []
    content {
      body_bytes     = backend_request.value.body_bytes
      headers_to_log = backend_request.value.headers_to_log

      dynamic "data_masking" {
        for_each = backend_request.value.data_masking != null ? [backend_request.value.data_masking] : []
        content {
          dynamic "headers" {
            for_each = data_masking.value.headers
            content {
              mode  = headers.value.mode
              value = headers.value.value
            }
          }

          dynamic "query_params" {
            for_each = data_masking.value.query_params
            content {
              mode  = query_params.value.mode
              value = query_params.value.value
            }
          }
        }
      }
    }
  }

  dynamic "backend_response" {
    for_each = each.value.backend_response != null ? [each.value.backend_response] : []
    content {
      body_bytes     = backend_response.value.body_bytes
      headers_to_log = backend_response.value.headers_to_log

      dynamic "data_masking" {
        for_each = backend_response.value.data_masking != null ? [backend_response.value.data_masking] : []
        content {
          dynamic "headers" {
            for_each = data_masking.value.headers
            content {
              mode  = headers.value.mode
              value = headers.value.value
            }
          }

          dynamic "query_params" {
            for_each = data_masking.value.query_params
            content {
              mode  = query_params.value.mode
              value = query_params.value.value
            }
          }
        }
      }
    }
  }
}
