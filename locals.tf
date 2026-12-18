locals {
  apim = provider::azurerm::parse_resource_id(var.api_management_id)

  apim_name = local.apim.resource_name
  rg_name   = local.apim.resource_group_name

  # One product-api link per (api, product) pair, keyed plan-known from the caller's literals.
  product_api_links = merge([
    for api_key, api in var.apis : {
      for product_key in api.products : "${api_key}-${product_key}" => {
        api_key     = api_key
        product_key = product_key
      }
    }
  ]...)

  # One operation policy per (api, operation id), keyed "api/operation" from the caller's literals.
  operation_policies = merge([
    for api_key, api in var.apis : {
      for operation_id, policy in api.operation_policies : "${api_key}/${operation_id}" => {
        api_key      = api_key
        operation_id = operation_id
        xml_content  = policy.xml_content
        xml_link     = policy.xml_link
      }
    }
  ]...)
}
