variable "name" {
  description = "VM name and guest hostname."
  type        = string
}

variable "cpu" {
  description = "Number of vCPUs."
  type        = number
  default     = 2
}

variable "memory_mb" {
  description = "Memory in MB."
  type        = number
  default     = 2048
}

variable "disk_gb" {
  description = "System disk size in GB. Never smaller than the template disk."
  type        = number
  default     = 30
}

variable "resource_pool_id" {
  description = "Resource pool (usually the cluster's root pool)."
  type        = string
}

variable "datastore_id" {
  description = "Datastore for the VM disk."
  type        = string
}

variable "folder" {
  description = "VM folder path."
  type        = string
}

variable "network_id" {
  description = "Port group the VM connects to."
  type        = string
}

variable "template" {
  description = "Properties of the template to clone, read from a vsphere_virtual_machine data source."
  type = object({
    uuid               = string
    guest_id           = string
    firmware           = string
    scsi_type          = string
    adapter_type       = string
    disk_size_gb       = number
    disk_thin          = bool
    disk_eagerly_scrub = bool
  })
}

variable "domain" {
  description = "Guest DNS domain."
  type        = string
}

variable "ipv4_address" {
  description = "Static IPv4 address."
  type        = string
}

variable "ipv4_netmask" {
  description = "Prefix length."
  type        = number
}

variable "ipv4_gateway" {
  description = "Default gateway."
  type        = string
}

variable "dns_servers" {
  description = "DNS servers."
  type        = list(string)
}
