variable "tenancy_ocid" {
  description = "Tenancy OCID. Preenchido automaticamente pelo OCI Resource Manager quando disponivel."
  type        = string
  default     = ""
}

variable "current_user_ocid" {
  description = "Current user OCID. Preenchido automaticamente pelo OCI Resource Manager quando disponivel."
  type        = string
  default     = ""
}

variable "region" {
  description = "Regiao OCI onde a topologia sera criada."
  type        = string
}

variable "compartment_ocid" {
  description = "Compartimento legado/automatico do Resource Manager. Use hub_compartment_ocid para escolher onde criar a HUB."
  type        = string
  default     = ""
}

variable "hub_compartment_ocid" {
  description = "Compartimento onde a VCN HUB, DRG e recursos auxiliares da HUB serao criados."
  type        = string
  default     = ""
}

variable "resource_prefix" {
  description = "Prefixo usado nos nomes dos recursos criados por este stack."
  type        = string
  default     = "na-dns"
}

variable "freeform_tags" {
  description = "Freeform tags aplicadas aos recursos criados."
  type        = map(string)
  default     = {}
}

variable "defined_tags" {
  description = "Defined tags aplicadas aos recursos criados. Exemplo: {\"Operations.CostCenter\" = \"42\"}."
  type        = map(string)
  default     = {}
}

variable "anchor_compartment_ocid" {
  description = "Compartimento onde esta a VCN do Network Anchor. Usado para facilitar a selecao no Resource Manager."
  type        = string
  default     = ""
}

variable "exadata_compartment_ocid" {
  description = "Compartimento onde esta a VCN multicloudnetworklink do Exadata DB@Azure. Usado para facilitar a selecao no Resource Manager."
  type        = string
  default     = ""
}

variable "anchor_vcn_id" {
  description = "OCID da VCN do Network Anchor."
  type        = string
}

variable "anchor_subnet_id" {
  description = "OCID da subnet primaria do Network Anchor onde endpoints DNS listener/forwarder devem existir ou ser criados."
  type        = string
}

variable "exadata_vcn_id" {
  description = "OCID da VCN multicloudnetworklink do Exadata DB@Azure."
  type        = string
}

variable "exadata_client_subnet_id" {
  description = "OCID da subnet client do Exadata DB@Azure onde o endpoint DNS forwarder sera criado."
  type        = string
}

variable "hub_vcn_display_name" {
  description = "Nome da VCN HUB."
  type        = string
  default     = "HUBVCN"
}

variable "hub_vcn_cidr_block" {
  description = "CIDR IPv4 da VCN HUB. Nao pode sobrepor a VCN do Network Anchor, VCN do Exadata ou redes Azure/on-prem."
  type        = string
  default     = "172.20.0.0/24"
}

variable "hub_vcn_dns_label" {
  description = "DNS label da VCN HUB. Use apenas letras/numeros, ate 15 caracteres."
  type        = string
  default     = "hubna"

  validation {
    condition     = can(regex("^[A-Za-z][A-Za-z0-9]{0,14}$", var.hub_vcn_dns_label))
    error_message = "hub_vcn_dns_label deve iniciar com letra, conter apenas letras/numeros e ter no maximo 15 caracteres."
  }
}

variable "hub_drg_display_name" {
  description = "Nome do DRG da VCN HUB."
  type        = string
  default     = "HUB_DRG"
}

variable "anchor_to_hub_lpg_display_name" {
  description = "Nome do LPG criado na VCN Network Anchor em direcao a VCN HUB. Vazio usa resource_prefix-anchor-to-hub."
  type        = string
  default     = ""
}

variable "exadata_to_hub_lpg_display_name" {
  description = "Nome do LPG criado na VCN Exadata em direcao a VCN HUB. Vazio usa resource_prefix-exadata-to-hub."
  type        = string
  default     = ""
}

variable "hub_to_anchor_lpg_display_name" {
  description = "Nome do LPG criado na VCN HUB em direcao a VCN Network Anchor. Vazio usa resource_prefix-hub-to-anchor."
  type        = string
  default     = ""
}

variable "hub_to_exadata_lpg_display_name" {
  description = "Nome do LPG criado na VCN HUB em direcao a VCN Exadata. Vazio usa resource_prefix-hub-to-exadata."
  type        = string
  default     = ""
}

variable "hub_drg_attachment_display_name" {
  description = "Nome do attachment da VCN HUB no DRG. Vazio usa resource_prefix-hub-vcn-attachment."
  type        = string
  default     = ""
}

variable "customer_dns_server_ip" {
  description = "IP do servidor DNS do cliente no Azure/on-prem para o modo simples."
  type        = string
  default     = ""
}

variable "customer_domains" {
  description = "Dominios do cliente a encaminhar no modo simples. Informe um ou mais dominios separados por virgula, ponto e virgula ou quebra de linha."
  type        = string
  default     = ""
}

variable "customer_dns_forward_rules" {
  description = "Campo legado em JSON para compatibilidade com versoes anteriores. Prefira additional_customer_dns_forward_rules."
  type        = string
  default     = ""

  validation {
    condition = trimspace(var.customer_dns_forward_rules) == "" || can(alltrue([
      for rule in jsondecode(var.customer_dns_forward_rules) :
      length(rule.domains) > 0 && length(trimspace(tostring(rule.destination_ip))) > 0
    ]))
    error_message = "customer_dns_forward_rules deve estar vazio ou conter JSON valido com domains e destination_ip em cada item."
  }
}

variable "additional_customer_dns_forward_rules" {
  description = "Regras DNS adicionais ao modo simples. Cada item tem dominios separados por virgula, ponto e virgula ou quebra de linha e um IP de servidor DNS de destino."
  type = list(object({
    domains        = string
    destination_ip = string
  }))
  default = []

  validation {
    condition = alltrue([
      for rule in var.additional_customer_dns_forward_rules :
      length(compact([
        for domain in split(",", replace(replace(replace(rule.domains, "\r\n", ","), "\n", ","), ";", ",")) :
        trimspace(domain)
      ])) > 0 && length(trimspace(rule.destination_ip)) > 0
    ])
    error_message = "Cada regra adicional deve conter pelo menos um dominio e um destination_ip."
  }
}

variable "exadata_dns_source_cidrs" {
  description = "CIDRs que podem consultar o listener do Network Anchor, separados por virgula, ponto e virgula ou quebra de linha. Vazio usa o CIDR da subnet client do Exadata."
  type        = string
  default     = ""
}

variable "additional_anchor_listener_source_cidrs" {
  description = "CIDRs adicionais autorizados a consultar o listener DNS do Network Anchor em TCP/UDP 53, separados por virgula, ponto e virgula ou quebra de linha. Mantido para compatibilidade; prefira anchor_listener_allowed_source_cidrs para controle explicito."
  type        = string
  default     = ""
}

variable "anchor_listener_allowed_source_cidrs" {
  description = "Lista explicita de CIDRs autorizados no NSG do listener do Network Anchor em TCP/UDP 53, separados por virgula, ponto e virgula ou quebra de linha. Vazio usa DNS do cliente /32, CIDRs Exadata e additional_anchor_listener_source_cidrs."
  type        = string
  default     = ""
}

variable "anchor_forward_allowed_destination_cidrs" {
  description = "CIDRs de destino permitidos no NSG do forward endpoint do Network Anchor em TCP/UDP 53, separados por virgula, ponto e virgula ou quebra de linha. Vazio usa os IPs de destino das regras DNS do cliente como /32."
  type        = string
  default     = ""
}

variable "exadata_forward_allowed_destination_cidrs" {
  description = "CIDRs de destino permitidos no NSG do forward endpoint da VCN Exadata em TCP/UDP 53, separados por virgula, ponto e virgula ou quebra de linha. Vazio usa o IP do listener do Network Anchor como /32."
  type        = string
  default     = ""
}

variable "create_exadata_forward_endpoint" {
  description = "Cria um endpoint DNS forwarder no resolver da VCN Exadata."
  type        = bool
  default     = true
}

variable "exadata_forward_endpoint_name" {
  description = "Nome do endpoint DNS forwarder da VCN Exadata. Se create_exadata_forward_endpoint=false, deve ser o nome do endpoint existente."
  type        = string
  default     = "exa_forwarder"
}

variable "exadata_forwarder_ip" {
  description = "IP fixo do forwarder da VCN Exadata. Opcional."
  type        = string
  default     = ""
}

variable "create_managed_nsgs" {
  description = "Cria NSG para o endpoint DNS forwarder do Exadata quando exadata_forward_nsg_id nao for informado. NSGs do Network Anchor sao existentes."
  type        = bool
  default     = true
}

variable "anchor_listener_nsg_id" {
  description = "OCID de NSG existente para o listener do Network Anchor. Vazio usa o primeiro NSG ja anexado ao endpoint listener, se existir."
  type        = string
  default     = ""
}

variable "anchor_forward_nsg_id" {
  description = "OCID de NSG existente para o forwarder do Network Anchor. Vazio usa o primeiro NSG ja anexado ao endpoint forwarder, se existir."
  type        = string
  default     = ""
}

variable "exadata_forward_nsg_id" {
  description = "OCID de NSG existente para o forwarder da VCN Exadata. Vazio cria NSG se create_managed_nsgs=true."
  type        = string
  default     = ""
}

variable "preserve_existing_resolver_rules" {
  description = "Preserva regras atuais dos resolvers Anchor e Exadata, filtrando as regras geradas para customer_domains para evitar duplicidade."
  type        = bool
  default     = true
}

variable "preserve_existing_anchor_attached_views" {
  description = "Preserva private views ja associadas ao resolver do Network Anchor."
  type        = bool
  default     = true
}
