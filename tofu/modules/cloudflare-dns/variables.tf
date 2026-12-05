variable "zone_ids" {
  type        = map(string)
  description = "Cloudflare zone ID by zone name. Every zone in records and follows_wan must be here."
}

variable "records" {
  type = map(map(object({
    type    = string
    name    = string
    content = optional(string)
    # A CAA record has data, not content.
    data = optional(object({
      flags = number
      tag   = string
      value = string
    }))
    ttl      = optional(number)
    proxied  = optional(bool, false)
    priority = optional(number)
    comment  = optional(string)
  })))
  default     = {}
  description = "Records by zone name, then by a key unique in the zone. Each becomes cloudflare_dns_record.this[\"<zone>/<key>\"]. Names in full, TXT contents as the API returns them, so a plan of a live zone is empty. A CAA record has data (flags, tag, value) and no content. Every other record has content and no data."

  validation {
    condition = alltrue(flatten([
      for zone_map in values(var.records) : [
        for r in values(zone_map) :
        r.type == "CAA" ? (r.data != null && r.content == null) : (r.content != null && r.data == null)
      ]
    ]))
    error_message = "A CAA record needs data and no content. Every other record needs content and no data."
  }
}

variable "default_ttl" {
  type        = number
  default     = 1
  description = "TTL of a record in records that sets none. 1 is Cloudflare's automatic TTL."
}

variable "follows_wan" {
  type = map(object({
    name    = string
    ttl     = number
    proxied = optional(bool, false)
    comment = string
  }))
  default     = {}
  description = "A records that point at the home, keyed \"<zone>/<key>\". The module appends \" [follows-wan]\" to the comment and ignores the address, which wan-dns keeps on the active WAN."

  validation {
    # Cloudflare's free plan allows 100 characters in a comment.
    condition     = alltrue([for r in values(var.follows_wan) : length("${r.comment} [follows-wan]") <= 100])
    error_message = "A follows_wan comment is longer than 86 characters, so with \" [follows-wan]\" it is over Cloudflare's 100."
  }
}

variable "wan_address" {
  type        = string
  default     = null
  description = "The address a new follows_wan record starts on (the primary WAN). Required when follows_wan is not empty."
}
