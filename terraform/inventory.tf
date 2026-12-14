# Builds the Ansible inventory from var.vms, so Terraform stays the single
# source of truth for hosts, IPs and groups. It is an output rather than a
# local_file: a file written in one CI job is gone in the next, which would make
# every plan show a change. After apply:
#   terraform output -raw ansible_inventory > ../ansible/inventory/hosts.yml

locals {
  ansible_groups = sort(distinct(flatten([for vm in values(var.vms) : vm.groups])))

  ansible_inventory = {
    all = {
      vars = {
        ansible_user = var.ansible_user
      }
      hosts = {
        for name, vm in var.vms : name => {
          ansible_host = module.vm[name].ip_address
        }
      }
      children = {
        for group in local.ansible_groups : group => {
          hosts = { for name, vm in var.vms : name => {} if contains(vm.groups, group) }
        }
      }
    }
  }
}
