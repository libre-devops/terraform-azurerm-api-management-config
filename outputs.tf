output "api_ids" {
  description = "Map of API key to resource id."
  value       = { for k, r in azurerm_api_management_api.this : k => r.id }
}

output "api_ids_zipmap" {
  description = "Map of API key to {name, id} for easy composition."
  value       = { for k, r in azurerm_api_management_api.this : k => { name = r.name, id = r.id } }
}

output "backend_ids" {
  description = "Map of backend key to resource id."
  value       = { for k, r in azurerm_api_management_backend.this : k => r.id }
}

output "logger_ids" {
  description = "Map of logger key to resource id."
  value       = { for k, r in azurerm_api_management_logger.this : k => r.id }
}

output "named_value_ids" {
  description = "Map of named value key to resource id."
  value       = { for k, r in azurerm_api_management_named_value.this : k => r.id }
}

output "product_ids" {
  description = "Map of product key to resource id."
  value       = { for k, r in azurerm_api_management_product.this : k => r.id }
}

output "subscription_ids" {
  description = "Map of subscription key to resource id."
  value       = { for k, r in azurerm_api_management_subscription.this : k => r.id }
}

output "subscription_primary_keys" {
  description = "Map of subscription key to its primary key; what a client presents in Ocp-Apim-Subscription-Key."
  value       = { for k, r in azurerm_api_management_subscription.this : k => r.primary_key }
  sensitive   = true
}
