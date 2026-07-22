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
}
