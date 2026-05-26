# Network Anchor DNS Hub para Oracle Exadata DB@Azure

Este pacote Terraform cria a topologia OCI descrita em `anchor_HUB.pdf` para resolucao DNS dinamica entre Oracle Exadata DB@Azure, Network Anchor e DNS do cliente.

## O que o stack cria

- VCN HUB com DRG.
- LPG da VCN HUB para a VCN do Network Anchor.
- LPG da VCN HUB para a VCN `multicloudnetworklink` do Exadata DB@Azure.
- Route table do attachment HUB VCN x DRG com rotas para Network Anchor e Exadata.
- Route table dos LPGs do HUB apontando o trafego entrante para o DRG.
- Rotas agregadas nas default route tables das VCNs Network Anchor e Exadata, sem substituir a lista existente de rotas.
- Regras em NSGs existentes do Network Anchor para DNS TCP/UDP 53.
- Endpoint forwarder no resolver da VCN Exadata.
- Regra no resolver Exadata para encaminhar dominios do cliente ao listener do Network Anchor.
- Regra no resolver Network Anchor para encaminhar dominios do cliente ao DNS do cliente.
- Associacao automatica da private view padrao da VCN Exadata ao resolver do Network Anchor, permitindo que o DNS do cliente resolva SCAN/nodes `*.oraclevcn.com` via listener do Anchor.

## Parametrizacao por tenancy

As redes existentes sao escolhidas por variavel, sem nomes fixos:

- `anchor_compartment_ocid`, `anchor_vcn_id`, `anchor_subnet_id`
- `exadata_compartment_ocid`, `exadata_vcn_id`, `exadata_client_subnet_id`
- `hub_compartment_ocid` para a VCN HUB nova, DRG, LPGs do lado HUB e route tables da HUB

Os nomes dos LPGs e do attachment da VCN HUB no DRG podem ser definidos no formulario. Se os campos ficarem vazios, o stack usa os nomes derivados de `resource_prefix`:

- `anchor_to_hub_lpg_display_name`
- `exadata_to_hub_lpg_display_name`
- `hub_to_anchor_lpg_display_name`
- `hub_to_exadata_lpg_display_name`
- `hub_drg_attachment_display_name`

As rotas do HUB e das spokes usam automaticamente os CIDRs das subnets escolhidas:

- `anchor_subnet_id` para o lado Network Anchor.
- `exadata_client_subnet_id` para o lado Exadata DB@Azure.

As regras DNS sao informadas pelo modo simples e, quando necessario, por regras adicionais:

- Modo simples: `customer_dns_server_ip` + `customer_domains`, com dominios separados por virgula, ponto e virgula ou quebra de linha.
- Regras adicionais: `additional_customer_dns_forward_rules`, usando o botao Add no Resource Manager para repetir os campos `domains` e `destination_ip`.

Exemplo HCL de regras adicionais:

```hcl
additional_customer_dns_forward_rules = [
  {
    domains        = "lab.example.com, branch.example.com"
    destination_ip = "172.19.1.5"
  },
  {
    domains        = "dmz.example.com"
    destination_ip = "172.19.1.6"
  }
]
```

Os endpoints listener e forwarder do Network Anchor sao descobertos no resolver da VCN Anchor. O stack usa o primeiro listener e o primeiro forwarder encontrados, e tambem tenta usar o primeiro NSG anexado a cada endpoint quando `anchor_listener_nsg_id` ou `anchor_forward_nsg_id` nao forem preenchidos.

O stack descobre automaticamente a private view padrao associada ao resolver da VCN Exadata e a adiciona ao resolver da VCN Anchor. Nenhum compartment ou OCID de private view precisa ser informado no formulario do Resource Manager.

Os CIDRs de NSG tambem sao variaveis. Quando preenchidos no Resource Manager, use valores separados por virgula, ponto e virgula ou quebra de linha:

- `anchor_listener_allowed_source_cidrs`: ingress TCP/UDP 53 no listener do Network Anchor. Se vazio, usa DNS do cliente /32, CIDRs Exadata e `additional_anchor_listener_source_cidrs`.
- `anchor_forward_allowed_destination_cidrs`: egress TCP/UDP 53 do forward endpoint do Network Anchor. Se vazio, usa os DNS de destino das regras como `/32`.
- `exadata_forward_allowed_destination_cidrs`: egress TCP/UDP 53 do forward endpoint do Exadata. Se vazio, usa o IP do listener do Network Anchor como `/32`.
- `exadata_dns_source_cidrs`: CIDRs dos nodes/client subnet que devem consultar o listener do Network Anchor.

## Fluxos DNS esperados

1. Exadata node consulta um FQDN do cliente, por exemplo `host.bolinha.xyz`, usando o resolver da VCN.
2. O resolver da VCN Exadata aplica a regra de forward para `bolinha.xyz`, sai pelo endpoint forwarder na subnet client e consulta o listener do Network Anchor.
3. O resolver do Network Anchor aplica a regra de forward para o DNS do cliente (`customer_dns_server_ip`) usando o forwarder do Anchor.
4. O DNS do cliente consulta nomes do Exadata em `oraclevcn.com` apontando um conditional forwarder para o IP do listener do Network Anchor, exposto no output `anchor_listener_endpoint_ip`.

## Uso no OCI Resource Manager

1. Compacte os arquivos deste diretorio em `.zip` ou use o arquivo `orm-network-anchor-dns.zip` gerado neste workspace.
2. Crie um stack no OCI Resource Manager usando o zip.
3. Preencha ao menos:
   - `region`
   - `hub_compartment_ocid`
   - `anchor_compartment_ocid`
   - `anchor_vcn_id`
   - `anchor_subnet_id`
   - `exadata_compartment_ocid`
   - `exadata_vcn_id`
   - `exadata_client_subnet_id`
   - `customer_dns_server_ip` e `customer_domains`; use `additional_customer_dns_forward_rules` quando precisar de mais pares dominio/destino
   - `hub_vcn_cidr_block`
4. Execute `Plan` e valide as mudancas de resolver, NSG e HUB antes do `Apply`. As rotas incrementais nas default route tables aparecem como `null_resource`; a lista final preservada e acrescida e montada pelo script no momento do `Apply`.
5. Apos o apply, configure no DNS do cliente/Azure um conditional forwarder para `oraclevcn.com` apontando para `anchor_listener_endpoint_ip`.

## Endpoints do Network Anchor

Os endpoints DNS do Network Anchor devem existir antes do apply. Eles sao criados pelo proprio Network Anchor, por isso o stack nao pergunta se deve cria-los e nao pede nomes no formulario do Resource Manager.

## Cuidado com recursos existentes

O provider Terraform da OCI gerencia regras de route table como uma lista dentro do recurso, nao como um recurso de regra individual. Para evitar que regras existentes sejam removidas, este stack nao usa `oci_core_default_route_table` para Anchor e Exadata. Em vez disso, usa `null_resource` com `local-exec` e OCI CLI para ler a route table no momento do apply, adicionar somente as rotas ausentes marcadas pelo stack e preservar todas as demais regras.

Se ja existir uma rota para o mesmo destino apontando para outro next hop, o apply falha com mensagem explicita. O stack nao sobrescreve rotas existentes porque isso poderia quebrar conectividade fora desta topologia.

No destroy, o mesmo script remove somente rotas que tenham a marca do stack na descricao e ainda apontem para o mesmo next hop gerado por este codigo. Rotas existentes, mesmo que tenham destinos parecidos, nao sao removidas se nao tiverem sido criadas pelo stack.

As regras de NSG sao criadas como recursos individuais `oci_core_network_security_group_security_rule`; regras ja existentes nos NSGs informados ou descobertos nao sao editadas nem removidas pelo stack.

O ambiente que executa o Terraform precisa ter OCI CLI disponivel e autenticado. Como `oci network route-table update --route-rules` substitui a lista inteira de regras, o script sempre le a route table atual, mescla apenas as rotas novas do stack e so entao chama a atualizacao.

## Regras de conectividade

O stack garante as seguintes rotas e regras DNS/NSG:

- Default route table do Network Anchor: destinos Exadata e HUB via LPG Anchor -> HUB.
- Default route table do Exadata: destinos Network Anchor e HUB via LPG Exadata -> HUB.
- Route table dos LPGs no HUB: `0.0.0.0/0` para o DRG do HUB.
- Route table do attachment HUB VCN x DRG: CIDR da subnet Anchor para o LPG HUB -> Anchor e CIDR da subnet Exadata para o LPG HUB -> Exadata.
- NSG listener do Anchor: ingress TCP/UDP 53 a partir dos DNS do cliente e da subnet client do Exadata, salvo quando `anchor_listener_allowed_source_cidrs` for preenchido explicitamente.
- NSG forwarder do Anchor: egress TCP/UDP 53 para os IPs/CIDRs dos DNS do cliente.
- NSG forwarder do Exadata: egress TCP/UDP 53 para o IP do listener do Network Anchor.

`oci_dns_resolver` gerencia o conjunto completo de regras do resolver. Este stack tenta preservar:

- regras existentes dos resolvers, removendo apenas possiveis duplicatas para os dominios informados;
- private views ja anexadas ao resolver do Network Anchor.

## Referencias

- Oracle Database@Azure DNS e Network Anchor DNS: https://docs.oracle.com/en-us/iaas/Content/database-at-azure/network-dns.htm
- Design de Network Anchor: https://docs.oracle.com/en-us/iaas/Content/database-at-azure/network-anchor-design.htm
- OCI Resolver Endpoints: https://docs.oracle.com/en-us/iaas/Content/Network/Concepts/dns-topic-resolver_endpoints.htm
- OCI Resolver Rules: https://docs.oracle.com/en-us/iaas/Content/Network/Concepts/dns-topic-resolver_rules.htm
- OCI Terraform data source `oci_dns_resolver`: https://registry.terraform.io/providers/oracle/oci/latest/docs/data-sources/dns_resolver
- OCI Transit Routing inside a hub VCN: https://docs.oracle.com/en-us/iaas/Content/Network/Tasks/transitrouting.htm
- OCI Resource Manager Terraform zip requirements: https://docs.oracle.com/en-us/iaas/Content/ResourceManager/Concepts/terraformconfigresourcemanager.htm
