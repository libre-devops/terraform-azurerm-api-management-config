# Minimal call: a Developer-tier instance from the estate api-management module, then the
# smallest useful gateway configuration: one API fronting a backend URL, one product, one
# subscription, one secret named value. Applied then destroyed in one CI run; the APIM create
# dominates the clock (30 to 45 minutes).
locals {
  location  = lookup(var.regions, var.loc, "uksouth")
  rg_name   = "rg-${var.short}-${var.loc}-${terraform.workspace}-001"
  apim_name = "apim-${var.short}-${var.loc}-${terraform.workspace}-001"
}

module "tags" {
  source  = "libre-devops/tags/azurerm"
  version = "~> 4.0"

  cost_centre     = "1888/67"
  owner           = "craig@craigthacker.dev"
  deployed_branch = var.deployed_branch
  deployed_repo   = var.deployed_repo
}

module "rg" {
  source  = "libre-devops/rg/azurerm"
  version = "~> 4.0"

  resource_groups = [{ name = local.rg_name, location = local.location, tags = module.tags.tags }]
}

module "api_management" {
  source  = "libre-devops/api-management/azurerm"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  api_managements = {
    (local.apim_name) = {
      publisher_name  = "Libre DevOps"
      publisher_email = "craig@craigthacker.dev"
    }
  }
}

module "api_management_config" {
  source = "../../"

  api_management_id = module.api_management.ids[local.apim_name]

  named_values = {
    example-backend-key = { value = "not-a-real-key", secret = true }
  }

  products = {
    internal-tools = { description = "Tools for internal consumers." }
  }

  apis = {
    httpbin = {
      path        = "httpbin"
      service_url = "https://httpbin.org"
      products    = ["internal-tools"]
    }
  }

  subscriptions = {
    ops-team = { product_key = "internal-tools" }
  }
}
