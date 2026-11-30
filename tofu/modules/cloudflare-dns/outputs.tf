output "zone_ids" {
  description = "Zone ID by zone name, as given."
  value       = var.zone_ids
}

output "follows_wan_marker" {
  description = "The comment marker wan-dns looks for."
  value       = local.follows_wan_marker
}
