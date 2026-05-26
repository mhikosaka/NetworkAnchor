#!/usr/bin/env python3
import base64
import json
import os
import shutil
import subprocess
import sys


def decode_rules(encoded):
    return json.loads(base64.b64decode(encoded).decode("utf-8"))


def route_key(rule):
    destination = rule.get("destination") or rule.get("cidrBlock") or rule.get("cidr-block")
    destination_type = (
        rule.get("destinationType")
        or rule.get("destination_type")
        or rule.get("destination-type")
        or "CIDR_BLOCK"
    )
    return f"{destination_type}|{destination}"


def network_entity_id(rule):
    return (
        rule.get("networkEntityId")
        or rule.get("network_entity_id")
        or rule.get("network-entity-id")
    )


def to_cli_rule(rule):
    destination = rule.get("destination") or rule.get("cidrBlock") or rule.get("cidr-block")
    destination_type = (
        rule.get("destinationType")
        or rule.get("destination_type")
        or rule.get("destination-type")
        or "CIDR_BLOCK"
    )
    cli_rule = {
        "networkEntityId": network_entity_id(rule),
    }
    if destination_type == "CIDR_BLOCK":
        cli_rule["cidrBlock"] = destination
    else:
        cli_rule["destination"] = destination
        cli_rule["destinationType"] = destination_type

    description = rule.get("description")
    if description:
        cli_rule["description"] = description
    return cli_rule


def run_oci(args, region):
    if not shutil.which("oci"):
        raise RuntimeError("OCI CLI nao encontrado no PATH do ambiente que executa o Terraform.")

    auth_modes = []
    if os.environ.get("OCI_CLI_AUTH"):
        auth_modes.append([])
    auth_modes.extend([
        ["--auth", "resource_principal"],
        ["--auth", "instance_principal"],
        [],
    ])

    errors = []
    for auth in auth_modes:
        cmd = ["oci", *args, "--region", region, "--output", "json", *auth]
        result = subprocess.run(cmd, capture_output=True, text=True)
        if result.returncode == 0:
            return result.stdout
        errors.append(result.stderr.strip() or result.stdout.strip())

    raise RuntimeError("Falha ao executar OCI CLI:\n" + "\n---\n".join(errors))


def get_route_rules(route_table_id, region):
    output = run_oci(["network", "route-table", "get", "--rt-id", route_table_id], region)
    payload = json.loads(output)
    return payload.get("data", {}).get("route-rules", [])


def update_route_rules(route_table_id, region, rules):
    rules_json = json.dumps([to_cli_rule(rule) for rule in rules], separators=(",", ":"))
    run_oci(
        [
            "network",
            "route-table",
            "update",
            "--rt-id",
            route_table_id,
            "--route-rules",
            rules_json,
            "--force",
        ],
        region,
    )


def upsert(route_table_id, marker, desired_rules, region):
    current_rules = get_route_rules(route_table_id, region)
    existing_rules_by_key = {route_key(rule): rule for rule in current_rules}
    next_rules = list(current_rules)
    added = 0

    for rule in desired_rules:
        key = route_key(rule)
        existing_rule = existing_rules_by_key.get(key)
        if existing_rule:
            if network_entity_id(existing_rule) != network_entity_id(rule):
                raise RuntimeError(
                    "Rota existente em "
                    f"{route_table_id} para {key} aponta para "
                    f"{network_entity_id(existing_rule)}. A stack nao altera rotas existentes; "
                    f"ajuste/remova o conflito manualmente antes de reaplicar."
                )
            continue
        rule_to_add = dict(rule)
        original_description = rule_to_add.get("description", "")
        rule_to_add["description"] = f"{marker} | {original_description}".strip()
        next_rules.append(rule_to_add)
        existing_rules_by_key[key] = rule_to_add
        added += 1

    if added:
        update_route_rules(route_table_id, region, next_rules)
    print(f"{route_table_id}: {added} rota(s) adicionada(s).")


def remove(route_table_id, marker, desired_rules, region):
    desired_rules_by_key = {route_key(rule): rule for rule in desired_rules}
    current_rules = get_route_rules(route_table_id, region)
    next_rules = []
    removed = 0

    for rule in current_rules:
        description = rule.get("description") or ""
        desired_rule = desired_rules_by_key.get(route_key(rule))
        if (
            desired_rule
            and marker in description
            and network_entity_id(rule) == network_entity_id(desired_rule)
        ):
            removed += 1
            continue
        next_rules.append(rule)

    if removed:
        update_route_rules(route_table_id, region, next_rules)
    print(f"{route_table_id}: {removed} rota(s) removida(s).")


def main():
    if len(sys.argv) != 6:
        print(
            "Uso: manage_route_rules.py <upsert|remove> <route_table_id> <marker> <rules_b64> <region>",
            file=sys.stderr,
        )
        return 2

    action, route_table_id, marker, rules_b64, region = sys.argv[1:]
    desired_rules = decode_rules(rules_b64)

    if action == "upsert":
        upsert(route_table_id, marker, desired_rules, region)
    elif action == "remove":
        remove(route_table_id, marker, desired_rules, region)
    else:
        raise ValueError(f"Acao invalida: {action}")

    return 0


if __name__ == "__main__":
    try:
        sys.exit(main())
    except Exception as exc:
        print(str(exc), file=sys.stderr)
        sys.exit(1)
