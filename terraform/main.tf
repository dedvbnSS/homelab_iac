data "vsphere_datacenter" "this" {
  name = var.datacenter
}

data "vsphere_compute_cluster" "this" {
  name          = var.cluster
  datacenter_id = data.vsphere_datacenter.this.id
}

data "vsphere_datastore" "this" {
  name          = var.datastore
  datacenter_id = data.vsphere_datacenter.this.id
}

data "vsphere_network" "this" {
  name          = var.network
  datacenter_id = data.vsphere_datacenter.this.id
}

data "vsphere_virtual_machine" "template" {
  name          = var.template
  datacenter_id = data.vsphere_datacenter.this.id
}

resource "vsphere_folder" "lab" {
  path          = var.folder
  type          = "vm"
  datacenter_id = data.vsphere_datacenter.this.id
}

module "vm" {
  source   = "./modules/vsphere-vm"
  for_each = var.vms

  name      = each.key
  cpu       = each.value.cpu
  memory_mb = each.value.memory_mb
  disk_gb   = each.value.disk_gb

  resource_pool_id = data.vsphere_compute_cluster.this.resource_pool_id
  datastore_id     = data.vsphere_datastore.this.id
  folder           = vsphere_folder.lab.path
  network_id       = data.vsphere_network.this.id

  template = {
    uuid               = data.vsphere_virtual_machine.template.id
    guest_id           = data.vsphere_virtual_machine.template.guest_id
    firmware           = data.vsphere_virtual_machine.template.firmware
    scsi_type          = data.vsphere_virtual_machine.template.scsi_type
    adapter_type       = data.vsphere_virtual_machine.template.network_interface_types[0]
    disk_size_gb       = data.vsphere_virtual_machine.template.disks[0].size
    disk_thin          = data.vsphere_virtual_machine.template.disks[0].thin_provisioned
    disk_eagerly_scrub = data.vsphere_virtual_machine.template.disks[0].eagerly_scrub
  }

  domain       = var.domain
  ipv4_address = each.value.ip
  ipv4_netmask = var.ipv4_netmask
  ipv4_gateway = var.ipv4_gateway
  dns_servers  = var.dns_servers
}
