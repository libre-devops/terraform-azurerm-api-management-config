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
