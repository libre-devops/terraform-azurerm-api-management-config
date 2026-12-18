# Plan-time tests with a mocked azurerm provider: the id parsing, the secure defaults, the
# cross-referencing by key, and the input validations.

mock_provider "azurerm" {}

variables {
  api_management_id = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-t/providers/Microsoft.ApiManagement/service/apim-t"

  named_values = {
    backend-key = { value = "supersecret", secret = true }
  }

  products = {
    internal-tools = {}
  }

  apis = {
    cidr-api = {
      path        = "cidr"
      service_url = "https://func.example.test/api"
      products    = ["internal-tools"]
    }
  }

  subscriptions = {
    ops-team = { product_key = "internal-tools" }
  }
}

run "ids_parse_and_defaults_hold" {
  command = plan

  assert {
    condition = (
      azurerm_api_management_api.this["cidr-api"].api_management_name == "apim-t" &&
      azurerm_api_management_api.this["cidr-api"].resource_group_name == "rg-t"
    )
    error_message = "The instance name and resource group parse from the id."
  }

  assert {
    condition = (
      azurerm_api_management_api.this["cidr-api"].subscription_required == true &&
      azurerm_api_management_api.this["cidr-api"].display_name == "cidr-api" &&
      tolist(azurerm_api_management_api.this["cidr-api"].protocols) == tolist(["https"])
    )
    error_message = "APIs default to https, subscription required, display name from the key."
  }

  assert {
    condition = (
      azurerm_api_management_subscription.this["ops-team"].allow_tracing == false &&
      azurerm_api_management_subscription.this["ops-team"].state == "active"
    )
    error_message = "Subscriptions default to active with tracing off."
  }

  assert {
    condition     = length(azurerm_api_management_product_api.this) == 1 && azurerm_api_management_product_api.this["cidr-api-internal-tools"].api_name == "cidr-api"
    error_message = "An API's products list becomes product-api links keyed api-product."
  }
}

run "rejects_a_named_value_with_both_sources" {
  command = plan

  variables {
    named_values = {
      bad = {
        value                = "x"
        value_from_key_vault = { secret_id = "https://kv.vault.azure.net/secrets/x" }
      }
    }
  }

  expect_failures = [var.named_values]
}

run "rejects_a_subscription_scoped_twice" {
  command = plan

  variables {
    subscriptions = {
      bad = { product_key = "p", api_key = "a" }
    }
  }

  expect_failures = [var.subscriptions]
}

run "diagnostics_take_a_logger_by_key_or_by_id" {
  command = plan

  variables {
    loggers = {
      app-insights = { application_insights = { connection_string = "InstrumentationKey=00000000-0000-0000-0000-000000000000" } }
    }

    apis = {
      by-key = {
        path       = "by-key"
        diagnostic = { logger_key = "app-insights" }
      }

      by-id = {
        path = "by-id"
        diagnostic = {
          identifier = "azuremonitor"
          logger_id  = "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-t/providers/Microsoft.ApiManagement/service/apim-t/loggers/azuremonitor"
        }
      }
    }
  }

  assert {
    condition     = azurerm_api_management_api_diagnostic.this["by-id"].api_management_logger_id == "/subscriptions/00000000-0000-0000-0000-000000000000/resourceGroups/rg-t/providers/Microsoft.ApiManagement/service/apim-t/loggers/azuremonitor"
    error_message = "logger_id passes straight through, so the built-in azuremonitor logger can be targeted."
  }

  assert {
    condition     = azurerm_api_management_api_diagnostic.this["by-id"].identifier == "azuremonitor"
    error_message = "The identifier is passed through."
  }

  assert {
    condition     = azurerm_api_management_api_diagnostic.this["by-key"].metrics_enabled == false
    error_message = "Custom metrics are off unless asked for."
  }

  assert {
    condition = (
      length(azurerm_api_management_api_diagnostic.this["by-key"].frontend_request) == 0 &&
      length(azurerm_api_management_api_diagnostic.this["by-key"].backend_response) == 0
    )
    error_message = "No body or header logging blocks are sent unless asked for."
  }
}

run "diagnostics_carry_metrics_and_body_logging" {
  command = plan

  variables {
    loggers = {
      app-insights = { application_insights = { connection_string = "InstrumentationKey=00000000-0000-0000-0000-000000000000" } }
    }

    apis = {
      llm = {
        path = "llm"
        diagnostic = {
          logger_key      = "app-insights"
          metrics_enabled = true
          frontend_request = {
            body_bytes     = 1024
            headers_to_log = ["Content-Type"]
            data_masking = {
              headers      = [{ mode = "Hide", value = "api-key" }]
              query_params = [{ mode = "Mask", value = "subscription-key" }]
            }
          }
          backend_response = { body_bytes = 8192 }
        }
      }
    }
  }

  assert {
    condition     = azurerm_api_management_api_diagnostic.this["llm"].metrics_enabled == true
    error_message = "metrics_enabled reaches the diagnostic, so llm-emit-token-metric output reaches Application Insights."
  }

  assert {
    condition = (
      azurerm_api_management_api_diagnostic.this["llm"].frontend_request[0].body_bytes == 1024 &&
      azurerm_api_management_api_diagnostic.this["llm"].frontend_request[0].data_masking[0].headers[0].mode == "Hide" &&
      azurerm_api_management_api_diagnostic.this["llm"].frontend_request[0].data_masking[0].query_params[0].value == "subscription-key" &&
      azurerm_api_management_api_diagnostic.this["llm"].backend_response[0].body_bytes == 8192
    )
    error_message = "The body logging blocks, with their data masking, reach the diagnostic."
  }

  assert {
    condition     = length(azurerm_api_management_api_diagnostic.this["llm"].frontend_response) == 0
    error_message = "Only the body logging blocks that are set are sent."
  }
}

run "rejects_a_diagnostic_with_two_loggers" {
  command = plan

  variables {
    loggers = { ai = { application_insights = { connection_string = "x" } } }
    apis = {
      bad = { diagnostic = { logger_key = "ai", logger_id = "/x/loggers/azuremonitor" } }
    }
  }

  expect_failures = [var.apis]
}

run "rejects_a_diagnostic_with_no_logger" {
  command = plan

  variables {
    apis = {
      bad = { diagnostic = {} }
    }
  }

  expect_failures = [var.apis]
}

run "rejects_a_logger_key_that_is_not_a_logger" {
  command = plan

  variables {
    apis = {
      bad = { diagnostic = { logger_key = "missing" } }
    }
  }

  expect_failures = [var.apis]
}

run "rejects_metrics_on_azure_monitor" {
  command = plan

  variables {
    apis = {
      bad = { diagnostic = { identifier = "azuremonitor", logger_id = "/x/loggers/azuremonitor", metrics_enabled = true } }
    }
  }

  expect_failures = [var.apis]
}

run "rejects_body_bytes_over_the_limit" {
  command = plan

  variables {
    apis = {
      bad = { diagnostic = { logger_id = "/x/loggers/ai", backend_request = { body_bytes = 8193 } } }
    }
  }

  expect_failures = [var.apis]
}

run "rejects_an_unknown_masking_mode" {
  command = plan

  variables {
    apis = {
      bad = { diagnostic = { logger_id = "/x/loggers/ai", frontend_request = { data_masking = { headers = [{ mode = "Redact", value = "api-key" }] } } } }
    }
  }

  expect_failures = [var.apis]
}

run "rejects_an_unknown_diagnostic_identifier" {
  command = plan

  variables {
    apis = {
      bad = { diagnostic = { identifier = "eventhub", logger_id = "/x/loggers/eh" } }
    }
  }

  expect_failures = [var.apis]
}

run "global_operation_and_fragment_policies" {
  command = plan

  variables {
    global_policy = { xml_content = "<policies><inbound><include-fragment fragment-id=\"cors\" /></inbound><backend><forward-request /></backend><outbound /><on-error /></policies>" }

    policy_fragments = {
      cors = { value = "<fragment><cors><allowed-origins><origin>*</origin></allowed-origins></cors></fragment>", description = "Shared CORS rules." }
    }

    apis = {
      cidr-api = {
        path        = "cidr"
        service_url = "https://func.example.test/api"
        operation_policies = {
          lookup = { xml_content = "<policies><inbound><base /></inbound><backend><base /></backend><outbound><base /></outbound><on-error><base /></on-error></policies>" }
          list   = { xml_link = "https://example.test/policy.xml" }
        }
      }
    }
  }

  assert {
    condition     = azurerm_api_management_policy.this["global"].api_management_id == var.api_management_id
    error_message = "The global policy targets the instance by id."
  }

  assert {
    condition     = length(azurerm_api_management_policy.this) == 1
    error_message = "Setting global_policy creates the one global policy."
  }

  assert {
    condition = (
      length(azurerm_api_management_api_operation_policy.this) == 2 &&
      azurerm_api_management_api_operation_policy.this["cidr-api/lookup"].operation_id == "lookup" &&
      azurerm_api_management_api_operation_policy.this["cidr-api/lookup"].api_name == "cidr-api" &&
      azurerm_api_management_api_operation_policy.this["cidr-api/list"].xml_link == "https://example.test/policy.xml"
    )
    error_message = "Operation policies key by api/operation and carry their XML or link."
  }

  assert {
    condition = (
      azurerm_api_management_policy_fragment.this["cors"].name == "cors" &&
      azurerm_api_management_policy_fragment.this["cors"].format == "xml" &&
      azurerm_api_management_policy_fragment.this["cors"].api_management_id == var.api_management_id
    )
    error_message = "Fragments are named by key, default to the xml format, and target the instance by id."
  }
}

run "no_global_policy_by_default" {
  command = plan

  assert {
    condition     = length(azurerm_api_management_policy.this) == 0 && output.global_policy_id == null
    error_message = "The global policy is left alone unless global_policy is set."
  }
}

run "rejects_a_global_policy_with_both_sources" {
  command = plan

  variables {
    global_policy = { xml_content = "<policies />", xml_link = "https://example.test/policy.xml" }
  }

  expect_failures = [var.global_policy]
}

run "rejects_an_operation_policy_with_no_source" {
  command = plan

  variables {
    apis = {
      bad = { operation_policies = { op = {} } }
    }
  }

  expect_failures = [var.apis]
}

run "rejects_an_unknown_fragment_format" {
  command = plan

  variables {
    policy_fragments = {
      bad = { value = "<fragment />", format = "json" }
    }
  }

  expect_failures = [var.policy_fragments]
}
