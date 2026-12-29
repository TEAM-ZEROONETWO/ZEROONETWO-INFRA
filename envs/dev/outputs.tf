output "api_url" {
  value = module.compute.api_url
}

output "function_names" {
  value = module.compute.function_names
}

output "photo_bucket" {
  value     = module.storage.bucket_name
  sensitive = true
}
