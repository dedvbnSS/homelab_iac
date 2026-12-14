resource "vsphere_virtual_machine" "this" {
  name             = var.name
  resource_pool_id = var.resource_pool_id
  datastore_id     = var.datastore_id
  folder           = var.folder

  num_cpus  = var.cpu
  memory    = var.memory_mb
  guest_id  = var.template.guest_id
  firmware  = var.template.firmware
  scsi_type = var.template.scsi_type

  # Wait for the guest to report the static IP before Ansible runs.
  wait_for_guest_net_timeout = 5

  network_interface {
    network_id   = var.network_id
    adapter_type = var.template.adapter_type
  }

  disk {
    label            = "disk0"
    size             = max(var.disk_gb, var.template.disk_size_gb)
    thin_provisioned = var.template.disk_thin
    eagerly_scrub    = var.template.disk_eagerly_scrub
  }

  clone {
    template_uuid = var.template.uuid

    customize {
      linux_options {
        host_name = var.name
        domain    = var.domain
      }

      network_interface {
        ipv4_address = var.ipv4_address
        ipv4_netmask = var.ipv4_netmask
      }

      ipv4_gateway    = var.ipv4_gateway
      dns_server_list = var.dns_servers
      dns_suffix_list = [var.domain]
    }
  }

  lifecycle {
    # A rebuilt template must not recreate running VMs; roll them deliberately.
    ignore_changes = [clone[0].template_uuid]
  }
}
