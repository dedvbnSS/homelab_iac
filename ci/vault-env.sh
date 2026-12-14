#!/bin/sh
# Sourced by GitLab CI jobs: `. ci/vault-env.sh`
#
# Logs in to HashiCorp Vault with the job's GitLab ID token (JWT auth, so no
# static Vault token is stored in GitLab) and exports the secrets the job needs.
#
# Required variables:
#   VAULT_ADDR      Vault URL, e.g. https://vault.lab.local:8200 (CI/CD variable)
#   VAULT_ID_TOKEN  set by `id_tokens:` in the job
#   VAULT_SECRETS   what to export: "terraform" or "ansible"
# Optional:
#   VAULT_ROLE      JWT auth role, default "homelab-iac"
#
# Expected KV v2 secrets (engine mounted at secret/):
#   secret/homelab/vsphere  username, password
#   secret/homelab/ansible  ssh_private_key

vault_login() {
    : "${VAULT_ADDR:?VAULT_ADDR is not set}"
    : "${VAULT_ID_TOKEN:?VAULT_ID_TOKEN is not set: add id_tokens to the job}"

    VAULT_TOKEN=$(curl -sSf --request POST \
        --data "{\"role\":\"${VAULT_ROLE:-homelab-iac}\",\"jwt\":\"${VAULT_ID_TOKEN}\"}" \
        "${VAULT_ADDR}/v1/auth/jwt/login" | jq -er '.auth.client_token') || return 1
    export VAULT_TOKEN
}

# vault_kv PATH FIELD: prints one field of a KV v2 secret.
vault_kv() {
    curl -sSf --header "X-Vault-Token: ${VAULT_TOKEN}" \
        "${VAULT_ADDR}/v1/secret/data/$1" | jq -er --arg f "$2" '.data.data[$f]'
}

vault_login || { echo "Vault login failed" >&2; return 1; }

case "${VAULT_SECRETS:-}" in
    terraform)
        TF_VAR_vsphere_user=$(vault_kv homelab/vsphere username) || return 1
        TF_VAR_vsphere_password=$(vault_kv homelab/vsphere password) || return 1
        export TF_VAR_vsphere_user TF_VAR_vsphere_password
        ;;
    ansible)
        ANSIBLE_PRIVATE_KEY_FILE=$(mktemp) || return 1
        chmod 600 "$ANSIBLE_PRIVATE_KEY_FILE"
        vault_kv homelab/ansible ssh_private_key > "$ANSIBLE_PRIVATE_KEY_FILE" || return 1
        export ANSIBLE_PRIVATE_KEY_FILE
        ;;
    *)
        echo "VAULT_SECRETS must be 'terraform' or 'ansible'" >&2
        return 1
        ;;
esac

echo "Vault secrets for '${VAULT_SECRETS}' loaded"
