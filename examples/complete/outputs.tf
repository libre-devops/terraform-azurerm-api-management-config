output "api_ids" {
  description = "The API ids."
  value       = module.api_management_config.api_ids
}

output "gateway_urls" {
  description = "The gateway base URLs."
  value       = module.api_management.gateway_urls
}
