locals {
  # Naming locals/constants
  name_prefix = lower(var.name_prefix)
  name_suffix = lower(var.name_suffix)

  name                    = coalesce(var.custom_name, data.azurecaf_name.vm.result)
  hostname                = coalesce(var.computer_name, local.name)
  os_disk_name            = coalesce(var.os_disk_custom_name, "${local.name}-osdisk")
  public_ip_name          = coalesce(var.public_ip_custom_name, data.azurecaf_name.pub_ip.result)
  nic_name                = coalesce(var.nic_custom_name, data.azurecaf_name.nic.result)
  ip_configuration_name   = coalesce(var.ip_configuration_custom_name, "${local.name}-nic-ipconfig")
  ipv6_configuration_name = coalesce(var.ipv6_configuration_custom_name, "${local.name}-nic-ipconfig-ipv6")
  dcr_name                = coalesce(var.dcr_custom_name, format("dcra-%s", azurerm_linux_virtual_machine.main.name))
}
