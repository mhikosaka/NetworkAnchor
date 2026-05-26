locals {
  name_prefix        = var.resource_prefix
  hub_compartment_id = trimspace(var.hub_compartment_ocid) != "" ? var.hub_compartment_ocid : var.compartment_ocid

  anchor_to_hub_lpg_display_name   = trimspace(var.anchor_to_hub_lpg_display_name) != "" ? var.anchor_to_hub_lpg_display_name : "${local.name_prefix}-anchor-to-hub"
  exadata_to_hub_lpg_display_name  = trimspace(var.exadata_to_hub_lpg_display_name) != "" ? var.exadata_to_hub_lpg_display_name : "${local.name_prefix}-exadata-to-hub"
  hub_to_anchor_lpg_display_name   = trimspace(var.hub_to_anchor_lpg_display_name) != "" ? var.hub_to_anchor_lpg_display_name : "${local.name_prefix}-hub-to-anchor"
  hub_to_exadata_lpg_display_name  = trimspace(var.hub_to_exadata_lpg_display_name) != "" ? var.hub_to_exadata_lpg_display_name : "${local.name_prefix}-hub-to-exadata"
  hub_drg_attachment_display_name  = trimspace(var.hub_drg_attachment_display_name) != "" ? var.hub_drg_attachment_display_name : "${local.name_prefix}-hub-vcn-attachment"

  anchor_resolver_id  = data.oci_core_vcn_dns_resolver_association.anchor.dns_resolver_id
  exadata_resolver_id = data.oci_core_vcn_dns_resolver_association.exadata.dns_resolver_id

  customer_domain_values = distinct(compact([
    for domain in split(",", replace(replace(replace(var.customer_domains, "\r\n", ","), "\n", ","), ";", ",")) :
    trimspace(domain)
  ]))

  legacy_customer_dns_forward_rule_values = trimspace(var.customer_dns_forward_rules) == "" ? [] : [
    for rule in jsondecode(var.customer_dns_forward_rules) : {
      domains = distinct(compact([
        for domain in try(rule.domains == null ? [] : rule.domains, []) : trimspace(tostring(domain))
      ]))
      destination_ip = trimspace(coalesce(try(tostring(rule.destination_ip), ""), ""))
      client_address_conditions = distinct(compact([
        for condition in try(rule.client_address_conditions == null ? [] : rule.client_address_conditions, []) : trimspace(tostring(condition))
      ]))
    }
  ]

  simple_customer_dns_forward_rule_values = trimspace(var.customer_dns_server_ip) != "" && length(local.customer_domain_values) > 0 ? [
    {
      domains                   = local.customer_domain_values
      destination_ip            = trimspace(var.customer_dns_server_ip)
      client_address_conditions = []
    }
  ] : []

  additional_customer_dns_forward_rule_values = [
    for rule in var.additional_customer_dns_forward_rules : {
      domains = distinct(compact([
        for domain in split(",", replace(replace(replace(rule.domains, "\r\n", ","), "\n", ","), ";", ",")) :
        trimspace(domain)
      ]))
      destination_ip            = trimspace(rule.destination_ip)
      client_address_conditions = []
    }
  ]

  interactive_customer_dns_forward_rule_values = concat(
    local.simple_customer_dns_forward_rule_values,
    local.additional_customer_dns_forward_rule_values
  )

  exadata_dns_source_cidr_values = distinct(compact([
    for cidr in split(",", replace(replace(replace(var.exadata_dns_source_cidrs, "\r\n", ","), "\n", ","), ";", ",")) :
    trimspace(cidr)
  ]))

  additional_anchor_listener_source_cidr_values = distinct(compact([
    for cidr in split(",", replace(replace(replace(var.additional_anchor_listener_source_cidrs, "\r\n", ","), "\n", ","), ";", ",")) :
    trimspace(cidr)
  ]))

  anchor_listener_allowed_source_cidr_values = distinct(compact([
    for cidr in split(",", replace(replace(replace(var.anchor_listener_allowed_source_cidrs, "\r\n", ","), "\n", ","), ";", ",")) :
    trimspace(cidr)
  ]))

  anchor_forward_allowed_destination_cidr_values = distinct(compact([
    for cidr in split(",", replace(replace(replace(var.anchor_forward_allowed_destination_cidrs, "\r\n", ","), "\n", ","), ";", ",")) :
    trimspace(cidr)
  ]))

  exadata_forward_allowed_destination_cidr_values = distinct(compact([
    for cidr in split(",", replace(replace(replace(var.exadata_forward_allowed_destination_cidrs, "\r\n", ","), "\n", ","), ";", ",")) :
    trimspace(cidr)
  ]))

  effective_customer_dns_forward_rules = length(local.interactive_customer_dns_forward_rule_values) > 0 ? local.interactive_customer_dns_forward_rule_values : local.legacy_customer_dns_forward_rule_values

  customer_dns_server_ips   = distinct([for rule in local.effective_customer_dns_forward_rules : rule.destination_ip if trimspace(rule.destination_ip) != ""])
  customer_dns_server_cidrs = [for ip in local.customer_dns_server_ips : "${ip}/32"]
  customer_domains          = distinct(flatten([for rule in local.effective_customer_dns_forward_rules : rule.domains]))
  customer_domain_set       = toset([for domain in local.customer_domains : lower(trim(domain, "."))])

  # Only the selected primary subnets need transit routes for the DNS flow.
  anchor_route_cidrs  = [data.oci_core_subnet.anchor.cidr_block]
  exadata_route_cidrs = [data.oci_core_subnet.exadata_client.cidr_block]

  exadata_dns_source_cidrs = length(local.exadata_dns_source_cidr_values) > 0 ? local.exadata_dns_source_cidr_values : local.exadata_route_cidrs

  default_anchor_listener_sources = distinct(concat(
    local.customer_dns_server_cidrs,
    local.exadata_dns_source_cidrs,
    local.additional_anchor_listener_source_cidr_values
  ))

  anchor_listener_sources = length(local.anchor_listener_allowed_source_cidr_values) > 0 ? local.anchor_listener_allowed_source_cidr_values : local.default_anchor_listener_sources

  anchor_listener_endpoint_candidates = [
    for endpoint in data.oci_dns_resolver_endpoints.anchor.resolver_endpoints : endpoint
    if endpoint.is_listening
  ]

  anchor_forward_endpoint_candidates = [
    for endpoint in data.oci_dns_resolver_endpoints.anchor.resolver_endpoints : endpoint
    if endpoint.is_forwarding
  ]

  anchor_listener_endpoint = local.anchor_listener_endpoint_candidates[0]
  anchor_forward_endpoint  = local.anchor_forward_endpoint_candidates[0]

  anchor_listener_ip            = local.anchor_listener_endpoint.listening_address
  anchor_listener_cidr          = "${local.anchor_listener_ip}/32"
  anchor_forward_endpoint_name  = local.anchor_forward_endpoint.name
  exadata_private_view_id       = data.oci_dns_resolver.exadata.default_view_id
  anchor_listener_nsg_id        = var.anchor_listener_nsg_id != "" ? var.anchor_listener_nsg_id : try(local.anchor_listener_endpoint.nsg_ids[0], "")
  anchor_forward_nsg_id         = var.anchor_forward_nsg_id != "" ? var.anchor_forward_nsg_id : try(local.anchor_forward_endpoint.nsg_ids[0], "")
  exadata_forward_nsg_id        = var.exadata_forward_nsg_id != "" ? var.exadata_forward_nsg_id : (var.create_managed_nsgs ? oci_core_network_security_group.exadata_forward[0].id : "")
  exadata_forward_nsg_ids       = var.exadata_forward_nsg_id != "" ? [var.exadata_forward_nsg_id] : (var.create_managed_nsgs ? [oci_core_network_security_group.exadata_forward[0].id] : [])
  exadata_forward_nsg_enabled   = var.exadata_forward_nsg_id != "" || var.create_managed_nsgs
  anchor_forward_destination_cidrs  = length(local.anchor_forward_allowed_destination_cidr_values) > 0 ? local.anchor_forward_allowed_destination_cidr_values : local.customer_dns_server_cidrs
  exadata_forward_destination_cidrs = length(local.exadata_forward_allowed_destination_cidr_values) > 0 ? local.exadata_forward_allowed_destination_cidr_values : [local.anchor_listener_cidr]
  exadata_forward_destination_cidr_map = local.exadata_forward_nsg_enabled ? {
    for cidr in local.exadata_forward_destination_cidrs : cidr => cidr
  } : {}

  anchor_default_route_table_id  = data.oci_core_vcn.anchor.default_route_table_id
  exadata_default_route_table_id = data.oci_core_vcn.exadata.default_route_table_id
  anchor_route_marker           = "orm-network-anchor-dns:${local.name_prefix}:anchor-default-rt"
  exadata_route_marker          = "orm-network-anchor-dns:${local.name_prefix}:exadata-default-rt"

  anchor_generated_route_rules = [
    for cidr in distinct(concat(local.exadata_route_cidrs, [var.hub_vcn_cidr_block])) : {
      destination       = cidr
      destination_type  = "CIDR_BLOCK"
      network_entity_id = oci_core_local_peering_gateway.anchor_to_hub.id
      description       = "To Exadata/HUB through Network Anchor hub LPG"
    }
  ]

  exadata_generated_route_rules = [
    for cidr in distinct(concat(local.anchor_route_cidrs, [var.hub_vcn_cidr_block])) : {
      destination       = cidr
      destination_type  = "CIDR_BLOCK"
      network_entity_id = oci_core_local_peering_gateway.exadata_to_hub.id
      description       = "To Network Anchor/HUB through Exadata hub LPG"
    }
  ]

  hub_drg_attachment_route_rules = concat(
    [
      for cidr in local.anchor_route_cidrs : {
        destination       = cidr
        destination_type  = "CIDR_BLOCK"
        network_entity_id = oci_core_local_peering_gateway.hub_to_anchor.id
        description       = "To Network Anchor subnet"
      }
    ],
    [
      for cidr in local.exadata_route_cidrs : {
        destination       = cidr
        destination_type  = "CIDR_BLOCK"
        network_entity_id = oci_core_local_peering_gateway.hub_to_exadata.id
        description       = "To Exadata client subnet"
      }
    ]
  )

  existing_anchor_attached_view_ids = var.preserve_existing_anchor_attached_views ? [
    for view in try(data.oci_dns_resolver.anchor.attached_views, []) : view.view_id
  ] : []

  anchor_attached_view_ids = distinct(concat(
    local.existing_anchor_attached_view_ids,
    [local.exadata_private_view_id]
  ))

  generated_anchor_resolver_rules = [
    for rule in local.effective_customer_dns_forward_rules : {
      action                    = "FORWARD"
      destination_addresses     = [rule.destination_ip]
      source_endpoint_name      = local.anchor_forward_endpoint_name
      client_address_conditions = try(rule.client_address_conditions, [])
      qname_cover_conditions    = rule.domains
    }
    if trimspace(rule.destination_ip) != "" && length(rule.domains) > 0
  ]

  generated_exadata_resolver_rules = [
    for rule in local.effective_customer_dns_forward_rules : {
      action                    = "FORWARD"
      destination_addresses     = [local.anchor_listener_ip]
      source_endpoint_name      = var.exadata_forward_endpoint_name
      client_address_conditions = []
      qname_cover_conditions    = rule.domains
    }
    if trimspace(rule.destination_ip) != "" && length(rule.domains) > 0
  ]

  preserved_anchor_resolver_rules = var.preserve_existing_resolver_rules ? [
    for rule in try(data.oci_dns_resolver.anchor.rules, []) : {
      action                    = rule.action
      destination_addresses     = try(rule.destination_addresses, [])
      source_endpoint_name      = try(rule.source_endpoint_name, "")
      client_address_conditions = try(rule.client_address_conditions, null) == null ? [] : rule.client_address_conditions
      qname_cover_conditions    = try(rule.qname_cover_conditions, null) == null ? [] : rule.qname_cover_conditions
    }
    if !(
      try(rule.action, "") == "FORWARD" &&
      lower(try(rule.source_endpoint_name, "")) == lower(local.anchor_forward_endpoint_name) &&
      length(setintersection(
        toset([for domain in (try(rule.qname_cover_conditions, null) == null ? [] : rule.qname_cover_conditions) : lower(trim(domain, "."))]),
        local.customer_domain_set
      )) > 0
    )
  ] : []

  preserved_exadata_resolver_rules = var.preserve_existing_resolver_rules ? [
    for rule in try(data.oci_dns_resolver.exadata.rules, []) : {
      action                    = rule.action
      destination_addresses     = try(rule.destination_addresses, [])
      source_endpoint_name      = try(rule.source_endpoint_name, "")
      client_address_conditions = try(rule.client_address_conditions, null) == null ? [] : rule.client_address_conditions
      qname_cover_conditions    = try(rule.qname_cover_conditions, null) == null ? [] : rule.qname_cover_conditions
    }
    if !(
      try(rule.action, "") == "FORWARD" &&
      lower(try(rule.source_endpoint_name, "")) == lower(var.exadata_forward_endpoint_name) &&
      length(setintersection(
        toset([for domain in (try(rule.qname_cover_conditions, null) == null ? [] : rule.qname_cover_conditions) : lower(trim(domain, "."))]),
        local.customer_domain_set
      )) > 0
    )
  ] : []

  anchor_resolver_rules  = concat(local.generated_anchor_resolver_rules, local.preserved_anchor_resolver_rules)
  exadata_resolver_rules = concat(local.generated_exadata_resolver_rules, local.preserved_exadata_resolver_rules)
}
