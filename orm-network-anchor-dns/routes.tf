resource "null_resource" "anchor_default_route_rules" {
  triggers = {
    route_table_id = local.anchor_default_route_table_id
    marker         = local.anchor_route_marker
    region         = var.region
    rules_b64      = base64encode(jsonencode(local.anchor_generated_route_rules))
  }

  provisioner "local-exec" {
    command = "python3 '${path.module}/scripts/manage_route_rules.py' upsert '${self.triggers.route_table_id}' '${self.triggers.marker}' '${self.triggers.rules_b64}' '${self.triggers.region}'"
  }

  provisioner "local-exec" {
    when    = destroy
    command = "python3 '${path.module}/scripts/manage_route_rules.py' remove '${self.triggers.route_table_id}' '${self.triggers.marker}' '${self.triggers.rules_b64}' '${self.triggers.region}'"
  }

  depends_on = [
    oci_core_local_peering_gateway.anchor_to_hub,
    oci_core_local_peering_gateway.hub_to_anchor
  ]
}

resource "null_resource" "exadata_default_route_rules" {
  triggers = {
    route_table_id = local.exadata_default_route_table_id
    marker         = local.exadata_route_marker
    region         = var.region
    rules_b64      = base64encode(jsonencode(local.exadata_generated_route_rules))
  }

  provisioner "local-exec" {
    command = "python3 '${path.module}/scripts/manage_route_rules.py' upsert '${self.triggers.route_table_id}' '${self.triggers.marker}' '${self.triggers.rules_b64}' '${self.triggers.region}'"
  }

  provisioner "local-exec" {
    when    = destroy
    command = "python3 '${path.module}/scripts/manage_route_rules.py' remove '${self.triggers.route_table_id}' '${self.triggers.marker}' '${self.triggers.rules_b64}' '${self.triggers.region}'"
  }

  depends_on = [
    oci_core_local_peering_gateway.exadata_to_hub,
    oci_core_local_peering_gateway.hub_to_exadata
  ]
}
