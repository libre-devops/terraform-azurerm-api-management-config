provider "azurerm" {
  features {
    api_management {
      # A destroyed instance soft-deletes and its name collides on recreate; the CI self-test
      # applies and destroys the same names repeatedly, so destroy means purge here.
      purge_soft_delete_on_destroy = true
      recover_soft_deleted         = true
    }
  }

  storage_use_azuread = true
  use_oidc            = true

  # azurerm 5 registers no resource providers by default: list the ones this example uses.
  resource_providers_to_register = [
    "Microsoft.ApiManagement",
    "Microsoft.Insights",
    "Microsoft.OperationalInsights",
  ]
}
