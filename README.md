# homelab-iac

[![CI](https://github.com/dedvbnSS/homelab_iac/actions/workflows/ci.yml/badge.svg)](https://github.com/dedvbnSS/homelab_iac/actions/workflows/ci.yml)
![Terraform](https://img.shields.io/badge/Terraform-1.10-7B42BC?logo=terraform&logoColor=white)
![Ansible](https://img.shields.io/badge/Ansible-core%202.22-EE0000?logo=ansible&logoColor=white)
![VMware vSphere](https://img.shields.io/badge/VMware-vSphere-607078?logo=vmware&logoColor=white)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Infrastructure as Code for a VMware vSphere lab. **Terraform** clones Ubuntu VMs from a template, **Ansible** configures them, and **GitLab CI/CD** on a self-hosted runner runs the whole thing, with secrets pulled from **HashiCorp Vault** at job time.

> This is a sanitized public version of the setup I run. Names, addresses and sizes are examples, and no credentials or real topology are in this repository.

---

## How it works

```mermaid
flowchart LR
    dev["git push / merge request"] --> ci["GitLab CI<br/>self-hosted runner"]
    ci -- "JWT login, read secrets" --> vault[("HashiCorp Vault")]
    ci -- "state + lock" --> state[("GitLab-managed<br/>Terraform state")]
    ci -- "terraform plan / apply" --> vc["vCenter<br/>ESXi cluster"]
    vc -- "clone + guest customization" --> vms["VMs<br/>static IP, hostname"]
    ci -- "inventory from Terraform output,<br/>ansible-playbook" --> vms
```

1. `var.vms` in Terraform is the **single source of truth**: one map lists every VM with its IP, size and Ansible groups.
2. Terraform clones each VM from the template, sets hostname, static IP and DNS through VMware guest customization, and builds the **Ansible inventory** as an output.
3. Ansible applies the roles: base configuration and `node_exporter` everywhere, Docker on `docker_hosts`.

## Pipeline

| Stage | Job | Runs on | What it does |
|---|---|---|---|
| lint | `terraform:validate` | MR, main | `fmt -check`, `validate`, `terraform test` with a mocked vSphere provider |
| lint | `ansible:lint` | MR, main | `ansible-lint` with the strictest `production` profile |
| plan | `terraform:plan` | MR, main | Plan against vCenter, saved as an artifact for review |
| apply | `terraform:apply` | main, **manual** | Applies exactly the reviewed plan, exports the inventory |
| configure | `ansible:configure` | main | Runs `playbooks/site.yml` against the new inventory |

- **State** is stored in GitLab's built-in Terraform state backend, with locking. A `resource_group` makes sure only one job touches it at a time.
- **No static secrets in GitLab.** Each job gets a short-lived GitLab ID token (`id_tokens`), logs in to Vault with JWT auth and reads only what it needs: vCenter credentials for Terraform, the SSH key for Ansible ([`ci/vault-env.sh`](ci/vault-env.sh)).
- **Real addressing stays out of git.** The real `terraform.tfvars` is a File-type CI/CD variable. Only [`terraform.tfvars.example`](terraform/terraform.tfvars.example) is committed.

Checks that need no lab also run publicly on GitHub Actions, plus Molecule tests in Docker: see [CI](#testing).

## Repository layout

```
.
├── terraform/
│   ├── main.tf                  # data sources, folder, one module call per VM
│   ├── inventory.tf             # var.vms -> Ansible inventory
│   ├── variables.tf             # inputs with validation (IP, hostname, group names)
│   ├── outputs.tf
│   ├── terraform.tfvars.example
│   ├── modules/vsphere-vm/      # clone + guest customization of one VM
│   └── tests/                   # terraform test, vSphere provider mocked
├── ansible/
│   ├── playbooks/site.yml
│   ├── inventory/               # hosts.yml comes from Terraform (git-ignored)
│   │   └── group_vars/all.yml
│   ├── roles/
│   │   ├── common/              # packages, timezone, chrony, apt proxy, admin users, sshd hardening
│   │   ├── node_exporter/       # official release, checksum-verified, hardened systemd unit
│   │   └── docker/              # Docker Engine + Compose plugin, log rotation
│   └── molecule/default/        # converge site.yml, idempotence, verify
├── ci/
│   ├── vault-env.sh             # Vault JWT login, exports secrets for the job
│   └── requirements.txt         # pinned Python tooling
├── .gitlab-ci.yml               # deploy pipeline (self-hosted GitLab)
└── .github/workflows/ci.yml     # public checks (GitHub Actions)
```

## Ansible roles

| Role | What it sets up |
|---|---|
| `common` | Base packages; timezone; chrony with configurable NTP servers; optional Apt-Cacher-NG proxy; unattended upgrades; admin users with SSH keys and passwordless sudo (validated with `visudo`); sshd hardening drop-in validated with `sshd -t`: no passwords, no root login |
| `node_exporter` | Downloads the official release and checks its SHA-256 against `sha256sums.txt`; runs as an unprivileged user under a hardened systemd unit (`ProtectSystem=strict`); systemd collector and a textfile collector directory for custom metrics |
| `docker` | Official Docker apt repository (deb822, signed-by key), Docker Engine, Buildx and Compose plugins; `daemon.json` with log rotation and `live-restore`; adds users to the `docker` group |

All roles are idempotent: Molecule fails the build if a second run changes anything.

## Testing

| Check | Where | Covers |
|---|---|---|
| `terraform fmt`, `validate` | GitLab, GitHub | Syntax and types |
| `terraform test` | GitLab, GitHub | Inventory built from `var.vms` (groups, hosts, valid YAML), disk sizing, input validation rejects bad IPs and group names. vSphere is mocked, so no vCenter is needed |
| `tflint` | GitHub | Terraform recommended rules |
| `ansible-lint` (production profile) | GitLab, GitHub | Best practices, FQCN, idempotency hints |
| Molecule | GitHub | Runs the real `site.yml` on Ubuntu 24.04 and Debian 12 systemd containers, checks idempotence, then verifies: node_exporter serves metrics, chrony runs, timezone, sshd settings, sudo, Docker daemon and Compose |
| ShellCheck | GitHub | `ci/*.sh` |

## Running it yourself

### Terraform

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars     # edit for your vCenter
export TF_VAR_vsphere_user='svc-terraform@vsphere.local'
export TF_VAR_vsphere_password='...'

# Outside GitLab, keep state locally (*_override.tf is git-ignored):
printf 'terraform {\n  backend "local" {}\n}\n' > backend_override.tf

terraform init
terraform plan -out=plan.tfplan
terraform apply plan.tfplan
terraform output -raw ansible_inventory > ../ansible/inventory/hosts.yml
```

The template must have open-vm-tools and either cloud-init or Perl installed for guest customization, plus an `ansible` user with your SSH key.

### Ansible

```bash
cd ansible
pip install -r ../ci/requirements.txt
ansible-playbook playbooks/site.yml
```

### Tests

```bash
terraform -chdir=terraform test        # no vCenter needed
cd ansible && ansible-lint && molecule test   # needs Docker
```

## GitLab and Vault setup

CI/CD variables (Settings → CI/CD → Variables):

| Variable | Type | Value |
|---|---|---|
| `VAULT_ADDR` | Variable | `https://vault.lab.local:8200` |
| `TF_VARS_FILE` | **File**, protected | Content of the real `terraform.tfvars` |

Vault, once:

```bash
vault auth enable jwt
vault write auth/jwt/config \
    oidc_discovery_url="https://gitlab.lab.local" \
    bound_issuer="https://gitlab.lab.local"

vault policy write homelab-iac - <<'EOF'
path "secret/data/homelab/*" {
  capabilities = ["read"]
}
EOF

vault write auth/jwt/role/homelab-iac - <<'EOF'
{
  "role_type": "jwt",
  "user_claim": "user_login",
  "bound_audiences": ["https://vault.lab.local:8200"],
  "bound_claims": { "project_path": "infra/homelab-iac" },
  "token_policies": ["homelab-iac"],
  "token_ttl": "15m"
}
EOF

vault kv put secret/homelab/vsphere username='svc-terraform@vsphere.local' password='...'
vault kv put secret/homelab/ansible ssh_private_key=@ansible_ed25519
```

To give secrets only to protected branches, add `"ref_protected": "true"` to `bound_claims`.

## Roadmap

- [ ] `monitoring` role: Prometheus, Alertmanager (Discord), Grafana, Loki, Alloy on the `monitoring` group
- [ ] Kubernetes nodes and a cluster bootstrap
- [ ] Packer build for the VM template

## License

[MIT](LICENSE)
