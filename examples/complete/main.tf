# Complete call: the full configuration surface on one Developer-tier instance. An imported
# OpenAPI definition with an API-scope policy (rate limit plus backend routing), a product with
# its own policy, a backend with credentials from a secret named value and a circuit breaker, an
# Application Insights logger with an API diagnostic, and subscriptions at product and API scope.
# Uses -002 names so it coexists with the minimal stack in one self-test run.
locals {
  location  = lookup(var.regions, var.loc, "uksouth")
  rg_name   = "rg-${var.short}-${var.loc}-${terraform.workspace}-002"
  apim_name = "apim-${var.short}-${var.loc}-${terraform.workspace}-002"
  law_name  = "log-${var.short}-${var.loc}-${terraform.workspace}-002"
  appi_name = "appi-${var.short}-${var.loc}-${terraform.workspace}-002"

  echo_spec = jsonencode({
    openapi = "3.0.3"
    info    = { title = "Echo", version = "1.0.0" }
    paths = {
      "/get" = {
        get = {
          operationId = "echoGet"
          summary     = "Echo the request"
          responses   = { "200" = { description = "OK" } }
        }
      }
    }
  })

  api_policy = <<-XML
    <policies>
      <inbound>
        <base />
        <rate-limit calls="100" renewal-period="60" />
        <set-backend-service backend-id="httpbin" />
      </inbound>
      <backend><base /></backend>
      <outbound><base /></outbound>
      <on-error><base /></on-error>
    </policies>
  XML

  product_policy = <<-XML
    <policies>
      <inbound>
        <base />
        <set-header name="X-Served-By" exists-action="override">
          <value>libre-devops-apim</value>
        </set-header>
      </inbound>
      <backend><base /></backend>
      <outbound><base /></outbound>
      <on-error><base /></on-error>
    </policies>
  XML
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

module "law" {
  source  = "libre-devops/log-analytics-workspace/azurerm"
  version = "~> 4.0"

  resource_group_id = module.rg.ids[local.rg_name]
  location          = local.location
  tags              = module.tags.tags

  log_analytics_workspaces = {
    (local.law_name) = {}
  }
}

# No estate module wraps Application Insights yet; the raw resource is the exception the estate
# rules allow.
resource "azurerm_application_insights" "this" {
  resource_group_name = local.rg_name
  location            = local.location
  tags                = module.tags.tags

  name             = local.appi_name
  application_type = "web"
  workspace_id     = module.law.workspace_ids[local.law_name]

  depends_on = [module.rg]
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

  loggers = {
    app-insights = {
      description = "Gateway telemetry to Application Insights."
      resource_id = azurerm_application_insights.this.id
      application_insights = {
        connection_string = azurerm_application_insights.this.connection_string
      }
    }
  }

  named_values = {
    httpbin-api-key = { value = "not-a-real-key", secret = true, tags = ["example"] }
  }

  backends = {
    httpbin = {
      url         = "https://httpbin.org"
      protocol    = "http"
      description = "The example echo backend."

      credentials = {
        header = { X-Api-Key = "{{httpbin-api-key}}" }
      }

      circuit_breaker_rule = {
        name          = "trip-on-5xx"
        trip_duration = "PT1M"
        failure_condition = {
          interval_duration  = "PT1M"
          count              = 10
          status_code_ranges = [{ min = 500, max = 599 }]
        }
      }
    }
  }

  products = {
    internal-tools = {
      description        = "Tools for internal consumers."
      terms              = "Development instance; no service levels are offered or implied."
      policy_xml_content = local.product_policy
    }
  }

  apis = {
    echo = {
      display_name = "Echo API"
      path         = "echo"
      service_url  = "https://httpbin.org"
      description  = "Echoes requests back, via the httpbin backend."
      products     = ["internal-tools"]

      import = {
        content_format = "openapi+json"
        content_value  = local.echo_spec
      }

      policy_xml_content = local.api_policy

      diagnostic = {
        logger_key          = "app-insights"
        sampling_percentage = 100
        verbosity           = "information"
      }

      contact = { name = "Libre DevOps", email = "craig@craigthacker.dev", url = "https://libredevops.org" }
      license = { name = "MIT", url = "https://github.com/libre-devops/terraform-azurerm-api-management-config/blob/main/LICENSE" }
    }
  }

  subscriptions = {
    ops-team    = { product_key = "internal-tools" }
    echo-direct = { api_key = "echo", display_name = "Direct echo access" }
  }
}
