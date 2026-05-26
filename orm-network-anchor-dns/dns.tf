resource "oci_core_network_security_group" "exadata_forward" {
  count = var.create_managed_nsgs && var.exadata_forward_nsg_id == "" ? 1 : 0

  compartment_id = data.oci_core_vcn.exadata.compartment_id
  vcn_id         = var.exadata_vcn_id
  display_name   = "${local.name_prefix}-DNS_Forward_NSG"
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags
}

resource "oci_core_network_security_group_security_rule" "anchor_listener_tcp" {
  for_each = local.anchor_listener_nsg_id == "" ? toset([]) : toset(local.anchor_listener_sources)

  network_security_group_id = local.anchor_listener_nsg_id
  direction                 = "INGRESS"
  protocol                  = "6"
  source                    = each.value
  source_type               = "CIDR_BLOCK"
  stateless                 = false
  description               = "Allow TCP/53 DNS queries to Network Anchor listener"

  tcp_options {
    destination_port_range {
      min = 53
      max = 53
    }
  }
}

resource "oci_core_network_security_group_security_rule" "anchor_listener_udp" {
  for_each = local.anchor_listener_nsg_id == "" ? toset([]) : toset(local.anchor_listener_sources)

  network_security_group_id = local.anchor_listener_nsg_id
  direction                 = "INGRESS"
  protocol                  = "17"
  source                    = each.value
  source_type               = "CIDR_BLOCK"
  stateless                 = false
  description               = "Allow UDP/53 DNS queries to Network Anchor listener"

  udp_options {
    destination_port_range {
      min = 53
      max = 53
    }
  }
}

resource "oci_core_network_security_group_security_rule" "anchor_forward_tcp" {
  for_each = local.anchor_forward_nsg_id == "" ? toset([]) : toset(local.anchor_forward_destination_cidrs)

  network_security_group_id = local.anchor_forward_nsg_id
  direction                 = "EGRESS"
  protocol                  = "6"
  destination               = each.value
  destination_type          = "CIDR_BLOCK"
  stateless                 = false
  description               = "Allow TCP/53 from Network Anchor forwarder to customer DNS"

  tcp_options {
    destination_port_range {
      min = 53
      max = 53
    }
  }
}

resource "oci_core_network_security_group_security_rule" "anchor_forward_udp" {
  for_each = local.anchor_forward_nsg_id == "" ? toset([]) : toset(local.anchor_forward_destination_cidrs)

  network_security_group_id = local.anchor_forward_nsg_id
  direction                 = "EGRESS"
  protocol                  = "17"
  destination               = each.value
  destination_type          = "CIDR_BLOCK"
  stateless                 = false
  description               = "Allow UDP/53 from Network Anchor forwarder to customer DNS"

  udp_options {
    destination_port_range {
      min = 53
      max = 53
    }
  }
}

resource "oci_core_network_security_group_security_rule" "exadata_forward_tcp" {
  for_each = local.exadata_forward_destination_cidr_map

  network_security_group_id = local.exadata_forward_nsg_id
  direction                 = "EGRESS"
  protocol                  = "6"
  destination               = each.value
  destination_type          = "CIDR_BLOCK"
  stateless                 = false
  description               = "Allow TCP/53 from Exadata forwarder to Network Anchor listener"

  tcp_options {
    destination_port_range {
      min = 53
      max = 53
    }
  }
}

resource "oci_core_network_security_group_security_rule" "exadata_forward_udp" {
  for_each = local.exadata_forward_destination_cidr_map

  network_security_group_id = local.exadata_forward_nsg_id
  direction                 = "EGRESS"
  protocol                  = "17"
  destination               = each.value
  destination_type          = "CIDR_BLOCK"
  stateless                 = false
  description               = "Allow UDP/53 from Exadata forwarder to Network Anchor listener"

  udp_options {
    destination_port_range {
      min = 53
      max = 53
    }
  }
}

resource "oci_dns_resolver_endpoint" "exadata_forwarder" {
  count = var.create_exadata_forward_endpoint ? 1 : 0

  resolver_id        = local.exadata_resolver_id
  scope              = "PRIVATE"
  name               = var.exadata_forward_endpoint_name
  subnet_id          = var.exadata_client_subnet_id
  is_listening       = false
  is_forwarding      = true
  forwarding_address = var.exadata_forwarder_ip == "" ? null : var.exadata_forwarder_ip
  nsg_ids            = local.exadata_forward_nsg_ids
}

resource "oci_dns_resolver" "anchor" {
  resolver_id = local.anchor_resolver_id
  scope       = "PRIVATE"

  dynamic "attached_views" {
    for_each = local.anchor_attached_view_ids

    content {
      view_id = attached_views.value
    }
  }

  dynamic "rules" {
    for_each = local.anchor_resolver_rules

    content {
      action                    = rules.value.action
      destination_addresses     = rules.value.destination_addresses
      source_endpoint_name      = rules.value.source_endpoint_name
      client_address_conditions = rules.value.client_address_conditions
      qname_cover_conditions    = rules.value.qname_cover_conditions
    }
  }
}

resource "oci_dns_resolver" "exadata" {
  resolver_id = local.exadata_resolver_id
  scope       = "PRIVATE"

  dynamic "rules" {
    for_each = local.exadata_resolver_rules

    content {
      action                    = rules.value.action
      destination_addresses     = rules.value.destination_addresses
      source_endpoint_name      = rules.value.source_endpoint_name
      client_address_conditions = rules.value.client_address_conditions
      qname_cover_conditions    = rules.value.qname_cover_conditions
    }
  }

  depends_on = [
    oci_dns_resolver_endpoint.exadata_forwarder
  ]
}
