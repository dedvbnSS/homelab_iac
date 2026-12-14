output "id" {
  description = "Managed object ID of the VM."
  value       = vsphere_virtual_machine.this.moid
}

output "ip_address" {
  description = "Static IP the VM was customized with."
  value       = var.ipv4_address
}

output "disk_size_gb" {
  description = "Actual system disk size in GB."
  value       = vsphere_virtual_machine.this.disk[0].size
}
