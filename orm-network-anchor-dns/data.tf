data "oci_core_vcn" "anchor" {
  vcn_id = var.anchor_vcn_id
}

data "oci_core_vcn" "exadata" {
  vcn_id = var.exadata_vcn_id
}

data "oci_core_subnet" "anchor" {
  subnet_id = var.anchor_subnet_id
}

data "oci_core_subnet" "exadata_client" {
  subnet_id = var.exadata_client_subnet_id
}

data "oci_core_vcn_dns_resolver_association" "anchor" {
  vcn_id = var.anchor_vcn_id
}

data "oci_core_vcn_dns_resolver_association" "exadata" {
  vcn_id = var.exadata_vcn_id
}

data "oci_dns_resolver" "anchor" {
  resolver_id = data.oci_core_vcn_dns_resolver_association.anchor.dns_resolver_id
  scope       = "PRIVATE"
}

data "oci_dns_resolver" "exadata" {
  resolver_id = data.oci_core_vcn_dns_resolver_association.exadata.dns_resolver_id
  scope       = "PRIVATE"
}

data "oci_dns_resolver_endpoints" "anchor" {
  resolver_id = data.oci_core_vcn_dns_resolver_association.anchor.dns_resolver_id
  scope       = "PRIVATE"
}
