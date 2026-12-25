# The secure defaults of this module's APIs, products, backends and API diagnostics. In an HCP Terraform
# or Terraform Enterprise policy set they check every azurerm_api_management_api, _product, _backend and
# _api_diagnostic in a plan, whichever module or resource block it comes from.
policy {
  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = ">= 5.0.0, < 6.0.0"
    }
  }
}

resource_policy "azurerm_api_management_api" "encrypted_protocols_only" {
  enforcement_level = "advisory"

  enforce {
    condition = attrs.protocols != null ? core::alltrue([
      for protocol in attrs.protocols : protocol == "https" || protocol == "wss"
    ]) : false
    error_message = "Set protocols to https, or to wss for a WebSocket API, so that keys and data do not cross the network in clear text."
  }
}

resource_policy "azurerm_api_management_api" "api_needs_a_subscription_key" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.subscription_required == true
    error_message = "Set subscription_required to true, so that nobody calls the API without a key. Ignore this if a policy checks callers another way, such as with a token."
  }
}

resource_policy "azurerm_api_management_product" "product_needs_a_subscription_key" {
  enforcement_level = "advisory"

  enforce {
    condition     = attrs.subscription_required == true
    error_message = "Set subscription_required to true, because an open product lets its APIs be called without a key, even those that ask for one. Ignore this if the product's own policy checks callers another way."
  }
}

resource_policy "azurerm_api_management_backend" "backend_certificate_checked" {
  enforcement_level = "advisory"

  enforce {
    # Without a tls block, Azure checks both. With one, azurerm sends false for whichever is left out.
    condition = core::alltrue([
      for tls in attrs.tls : tls.validate_certificate_chain == true && tls.validate_certificate_name == true
    ])
    error_message = "Set validate_certificate_chain and validate_certificate_name to true in tls, so that the gateway sends requests only to the real backend. Ignore this if the backend has a self-signed certificate."
  }
}

resource_policy "azurerm_api_management_api_diagnostic" "bodies_not_logged" {
  enforcement_level = "advisory"

  enforce {
    # Left out of a block, no body is logged. A block that is left out is unknown in the plan, so each block
    # is judged by itself: a list of all four would be unknown too.
    condition = core::alltrue([
      for messages in [attrs.frontend_request, attrs.frontend_response, attrs.backend_request, attrs.backend_response] :
      core::alltrue([for message in messages : message.body_bytes == null || message.body_bytes == 0])
    ])
    error_message = "Leave out body_bytes, or set it to 0, because request and response bodies can carry secrets and personal data. Ignore this if you log them on purpose and control who can read the logs."
  }
}
