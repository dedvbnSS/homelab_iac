# --- vCenter connection -------------------------------------------------------
# Credentials are never stored in the repo: CI reads them from HashiCorp Vault
# and passes them as TF_VAR_vsphere_user / TF_VAR_vsphere_password.

variable "vsphere_server" {
  description = "vCenter hostname or IP."
  type        = string
}

variable "vsphere_user" {
  description = "vCenter user with rights to clone VMs."
  type        = string
  sensitive   = true
}

variable "vsphere_password" {
  description = "Password of vsphere_user."
  type        = string
  sensitive   = true
}

variable "vsphere_allow_unverified_ssl" {
  description = "Accept a self-signed vCenter certificate. Keep false outside a lab."
  type        = bool
  default     = false
}

# --- Placement ----------------------------------------------------------------

variable "datacenter" {
  description = "vSphere datacenter name."
  type        = string
}

variable "cluster" {
  description = "Compute cluster the VMs run in."
  type        = string
}

variable "datastore" {
  description = "Datastore for VM disks."
  type        = string
}

variable "network" {
  description = "Port group the VMs connect to."
  type        = string
}

variable "template" {
  description = "VM template to clone: Ubuntu/Debian with open-vm-tools and cloud-init or Perl for guest customization."
  type        = string
}

variable "folder" {
  description = "VM folder created for this lab."
  type        = string
  default     = "homelab"
}

# --- Guest network ------------------------------------------------------------

variable "domain" {
  description = "DNS domain of the VMs."
  type        = string
  default     = "lab.local"
}

variable "ipv4_netmask" {
  description = "Prefix length of the VM network."
  type        = number
  default     = 24
}

variable "ipv4_gateway" {
  description = "Default gateway of the VM network."
  type        = string
}

variable "dns_servers" {
  description = "DNS servers set inside the guests."
  type        = list(string)
}

# --- VMs ----------------------------------------------------------------------

variable "vms" {
  description = <<-EOT
    VMs to create, keyed by hostname. Each VM gets a static IP and is put into
    the listed Ansible groups in the generated inventory.
  EOT
  type = map(object({
    ip        = string
    cpu       = optional(number, 2)
    memory_mb = optional(number, 2048)
    disk_gb   = optional(number, 30)
    groups    = optional(list(string), [])
  }))

  validation {
    condition     = alltrue([for name, vm in var.vms : can(cidrhost("${vm.ip}/32", 0))])
    error_message = "Every VM needs a valid IPv4 address in ip."
  }

  validation {
    condition     = alltrue([for name, vm in var.vms : can(regex("^[a-z0-9-]{1,15}$", name))])
    error_message = "VM names must be 1-15 characters of a-z, 0-9 and '-' (they become hostnames)."
  }

  validation {
    condition     = alltrue(flatten([for vm in values(var.vms) : [for g in vm.groups : can(regex("^[a-z][a-z0-9_]*$", g))]]))
    error_message = "Ansible group names must start with a letter and use only a-z, 0-9 and '_'."
  }
}

variable "ansible_user" {
  description = "User Ansible connects as (created in the template)."
  type        = string
  default     = "ansible"
}
