policytest {
  targets = ["api_management_config.policy.hcl"]
}

# What the module builds when only the required inputs are given.
resource "azurerm_api_management_api" "module_defaults" {
  attrs = {
    protocols             = ["https"]
    subscription_required = true
  }
}

resource "azurerm_api_management_api" "secure_websocket" {
  attrs = {
    protocols             = ["wss"]
    subscription_required = true
  }
}

resource "azurerm_api_management_api" "http_beside_https" {
  expect_failure = true
  attrs = {
    protocols             = ["http", "https"]
    subscription_required = true
  }
}

resource "azurerm_api_management_api" "plain_websocket" {
  expect_failure = true
  attrs = {
    protocols             = ["ws"]
    subscription_required = true
  }
}

resource "azurerm_api_management_api" "protocols_not_set" {
  expect_failure = true
  attrs = {
    protocols             = null
    subscription_required = true
  }
}

resource "azurerm_api_management_api" "no_key_needed" {
  expect_failure = true
  attrs = {
    protocols             = ["https"]
    subscription_required = false
  }
}

# What the module builds when only the required inputs are given.
resource "azurerm_api_management_product" "module_defaults" {
  attrs = {
    subscription_required = true
  }
}

resource "azurerm_api_management_product" "open_product" {
  expect_failure = true
  attrs = {
    subscription_required = false
  }
}

# What the module builds when only the required inputs are given.
resource "azurerm_api_management_backend" "module_defaults" {
  attrs = {
    tls = [{ validate_certificate_chain = true, validate_certificate_name = true }]
  }
}

resource "azurerm_api_management_backend" "no_tls_block" {
  attrs = {
    tls = []
  }
}

resource "azurerm_api_management_backend" "chain_not_checked" {
  expect_failure = true
  attrs = {
    tls = [{ validate_certificate_chain = false, validate_certificate_name = true }]
  }
}

resource "azurerm_api_management_backend" "name_not_checked" {
  expect_failure = true
  attrs = {
    tls = [{ validate_certificate_chain = true, validate_certificate_name = false }]
  }
}

resource "azurerm_api_management_backend" "chain_not_set" {
  expect_failure = true
  attrs = {
    tls = [{ validate_certificate_chain = null, validate_certificate_name = true }]
  }
}

resource "azurerm_api_management_backend" "name_not_set" {
  expect_failure = true
  attrs = {
    tls = [{ validate_certificate_chain = true, validate_certificate_name = null }]
  }
}

# What the module builds when only the required inputs are given.
resource "azurerm_api_management_api_diagnostic" "module_defaults" {
  attrs = {
    frontend_request  = []
    frontend_response = []
    backend_request   = []
    backend_response  = []
  }
}

resource "azurerm_api_management_api_diagnostic" "headers_only" {
  attrs = {
    frontend_request  = [{ body_bytes = null, headers_to_log = ["Content-Type"] }]
    frontend_response = [{ body_bytes = 0, headers_to_log = ["Content-Type"] }]
    backend_request   = []
    backend_response  = []
  }
}

resource "azurerm_api_management_api_diagnostic" "frontend_request_body" {
  expect_failure = true
  attrs = {
    frontend_request  = [{ body_bytes = 1024 }]
    frontend_response = []
    backend_request   = []
    backend_response  = []
  }
}

resource "azurerm_api_management_api_diagnostic" "frontend_response_body" {
  expect_failure = true
  attrs = {
    frontend_request  = []
    frontend_response = [{ body_bytes = 1024 }]
    backend_request   = []
    backend_response  = []
  }
}

resource "azurerm_api_management_api_diagnostic" "backend_request_body" {
  expect_failure = true
  attrs = {
    frontend_request  = []
    frontend_response = []
    backend_request   = [{ body_bytes = 1024 }]
    backend_response  = []
  }
}

resource "azurerm_api_management_api_diagnostic" "backend_response_body" {
  expect_failure = true
  attrs = {
    frontend_request  = []
    frontend_response = []
    backend_request   = []
    backend_response  = [{ body_bytes = 8192 }]
  }
}
