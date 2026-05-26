output "hub_vcn_id" {
  description = "OCID da VCN HUB criada."
  value       = oci_core_vcn.hub.id
}

output "hub_compartment_id" {
  description = "Compartimento onde a VCN HUB e os recursos da HUB foram criados."
  value       = local.hub_compartment_id
}

output "hub_drg_id" {
  description = "OCID do DRG da VCN HUB."
  value       = oci_core_drg.hub.id
}

output "hub_drg_attachment_id" {
  description = "OCID do attachment HUB VCN x DRG."
  value       = oci_core_drg_attachment.hub.id
}

output "anchor_to_hub_lpg_id" {
  description = "OCID do LPG criado na VCN Network Anchor."
  value       = oci_core_local_peering_gateway.anchor_to_hub.id
}

output "exadata_to_hub_lpg_id" {
  description = "OCID do LPG criado na VCN Exadata."
  value       = oci_core_local_peering_gateway.exadata_to_hub.id
}

output "hub_to_anchor_lpg_id" {
  description = "OCID do LPG da VCN HUB pareado com Network Anchor."
  value       = oci_core_local_peering_gateway.hub_to_anchor.id
}

output "hub_to_exadata_lpg_id" {
  description = "OCID do LPG da VCN HUB pareado com Exadata."
  value       = oci_core_local_peering_gateway.hub_to_exadata.id
}

output "anchor_listener_endpoint_ip" {
  description = "IP do listener DNS do Network Anchor. Use como destino do conditional forwarder para oraclevcn.com no DNS do cliente."
  value       = local.anchor_listener_ip
}

output "anchor_forwarder_endpoint_ip" {
  description = "IP do forwarder DNS existente na VCN Network Anchor detectado pelo stack."
  value       = local.anchor_forward_endpoint.forwarding_address
}

output "exadata_forwarder_endpoint_ip" {
  description = "IP do forwarder DNS criado na VCN Exadata, se gerenciado por este stack."
  value       = var.create_exadata_forward_endpoint ? oci_dns_resolver_endpoint.exadata_forwarder[0].forwarding_address : var.exadata_forwarder_ip
}

output "azure_conditional_forwarder_oraclevcn" {
  description = "Configuracao esperada no DNS do cliente/Azure para resolver nomes OCI do Exadata."
  value       = "Forward oraclevcn.com to ${local.anchor_listener_ip}"
}

output "customer_domain_forwarding_summary" {
  description = "Resumo do encaminhamento dos dominios do cliente."
  value       = "Exadata resolver forwards ${join(", ", local.customer_domains)} to Network Anchor listener ${local.anchor_listener_ip}; Network Anchor resolver forwards to customer DNS IPs ${join(", ", local.customer_dns_server_ips)}."
}

output "anchor_listener_allowed_source_cidrs" {
  description = "CIDRs aplicados ao NSG do listener do Network Anchor."
  value       = local.anchor_listener_sources
}

output "anchor_forward_allowed_destination_cidrs" {
  description = "CIDRs de destino aplicados ao NSG do forwarder do Network Anchor."
  value       = local.anchor_forward_destination_cidrs
}

output "exadata_forward_allowed_destination_cidrs" {
  description = "CIDRs de destino aplicados ao NSG do forwarder da VCN Exadata."
  value       = local.exadata_forward_destination_cidrs
}

output "anchor_default_route_table_id" {
  description = "Default route table da VCN Network Anchor onde o stack agrega apenas as rotas necessarias."
  value       = local.anchor_default_route_table_id
}

output "exadata_default_route_table_id" {
  description = "Default route table da VCN Exadata onde o stack agrega apenas as rotas necessarias."
  value       = local.exadata_default_route_table_id
}

output "exadata_private_view_id_attached_to_anchor" {
  description = "Private view do Exadata associada ao resolver do Network Anchor."
  value       = local.exadata_private_view_id
}
