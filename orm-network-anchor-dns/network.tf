resource "oci_core_vcn" "hub" {
  compartment_id = local.hub_compartment_id
  cidr_block     = var.hub_vcn_cidr_block
  display_name   = var.hub_vcn_display_name
  dns_label      = var.hub_vcn_dns_label
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags
}

resource "oci_core_drg" "hub" {
  compartment_id = local.hub_compartment_id
  display_name   = var.hub_drg_display_name
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags
}

resource "oci_core_route_table" "hub_lpg_to_drg" {
  compartment_id = local.hub_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "${local.name_prefix}-LPG_to_DRG"
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags

  route_rules {
    destination       = "0.0.0.0/0"
    destination_type  = "CIDR_BLOCK"
    network_entity_id = oci_core_drg.hub.id
    description       = "All traffic entering HUB LPGs goes to HUB DRG"
  }
}

resource "oci_core_local_peering_gateway" "anchor_to_hub" {
  compartment_id = data.oci_core_vcn.anchor.compartment_id
  vcn_id         = var.anchor_vcn_id
  display_name   = local.anchor_to_hub_lpg_display_name
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags
}

resource "oci_core_local_peering_gateway" "exadata_to_hub" {
  compartment_id = data.oci_core_vcn.exadata.compartment_id
  vcn_id         = var.exadata_vcn_id
  display_name   = local.exadata_to_hub_lpg_display_name
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags
}

resource "oci_core_local_peering_gateway" "hub_to_anchor" {
  compartment_id = local.hub_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.hub_to_anchor_lpg_display_name
  peer_id        = oci_core_local_peering_gateway.anchor_to_hub.id
  route_table_id = oci_core_route_table.hub_lpg_to_drg.id
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags
}

resource "oci_core_local_peering_gateway" "hub_to_exadata" {
  compartment_id = local.hub_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = local.hub_to_exadata_lpg_display_name
  peer_id        = oci_core_local_peering_gateway.exadata_to_hub.id
  route_table_id = oci_core_route_table.hub_lpg_to_drg.id
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags
}

resource "oci_core_route_table" "hub_drg_attachment" {
  compartment_id = local.hub_compartment_id
  vcn_id         = oci_core_vcn.hub.id
  display_name   = "${local.name_prefix}-DRG_ATT_RT"
  defined_tags   = var.defined_tags
  freeform_tags  = var.freeform_tags

  dynamic "route_rules" {
    for_each = local.hub_drg_attachment_route_rules

    content {
      destination       = route_rules.value.destination
      destination_type  = route_rules.value.destination_type
      network_entity_id = route_rules.value.network_entity_id
      description       = route_rules.value.description
    }
  }
}

resource "oci_core_drg_attachment" "hub" {
  drg_id        = oci_core_drg.hub.id
  display_name  = local.hub_drg_attachment_display_name
  defined_tags  = var.defined_tags
  freeform_tags = var.freeform_tags

  network_details {
    id             = oci_core_vcn.hub.id
    type           = "VCN"
    route_table_id = oci_core_route_table.hub_drg_attachment.id
  }
}
