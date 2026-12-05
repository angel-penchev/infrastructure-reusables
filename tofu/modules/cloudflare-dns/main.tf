locals {
  # wan-dns (nixosModules.wan-dns) updates every A record whose comment carries
  # this marker.
  follows_wan_marker = "[follows-wan]"

  records = merge([
    for zone, zone_map in var.records : {
      for key, record in zone_map :
      "${zone}/${key}" => merge(record, { zone = zone, ttl = coalesce(record.ttl, var.default_ttl) })
    }
  ]...)
}

resource "cloudflare_dns_record" "this" {
  for_each = local.records

  zone_id  = var.zone_ids[each.value.zone]
  name     = each.value.name
  type     = each.value.type
  content  = each.value.content
  data     = each.value.data
  ttl      = each.value.ttl
  proxied  = each.value.proxied
  priority = each.value.priority
  comment  = each.value.comment
  settings = each.value.type == "CNAME" ? { flatten_cname = false } : null
}

resource "cloudflare_dns_record" "follows_wan" {
  for_each = var.follows_wan

  zone_id = var.zone_ids[split("/", each.key)[0]]
  name    = each.value.name
  type    = "A"
  content = var.wan_address
  ttl     = each.value.ttl
  proxied = each.value.proxied
  comment = "${each.value.comment} ${local.follows_wan_marker}"

  lifecycle {
    # wan-dns owns the address. An apply never moves a record back to the
    # primary WAN while the gateway runs on the other one.
    ignore_changes = [content]

    precondition {
      condition     = var.wan_address != null
      error_message = "wan_address is required when follows_wan is not empty."
    }
  }
}

# What wan-dns on the plane reads: the zones to search, since the token can't
# list them, and a policy for its OpenBao token, which reads that and the
# Cloudflare token (secret/cloudflare) alone.
resource "vault_kv_secret_v2" "cloudflare_zones" {
  mount     = "secret"
  name      = "cloudflare-zones"
  data_json = jsonencode(var.zone_ids)
}

resource "vault_policy" "wan_dns" {
  name   = "wan-dns"
  policy = <<-EOT
    path "secret/data/cloudflare" {
      capabilities = ["read"]
    }
    path "secret/data/cloudflare-zones" {
      capabilities = ["read"]
    }
  EOT
}
