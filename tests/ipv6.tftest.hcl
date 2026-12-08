# IPv6 IP configuration of the NIC, driven by `var.private_ipv6`: plan only, mocked providers, no Azure access
# Run from the module root: tofu init && tofu test

# The real provider still validates the configuration: IDs used by other resources must be valid Azure IDs
mock_provider "azurerm" {
  mock_resource "azurerm_network_interface" {
    defaults = {
      id = "/subscriptions/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee/resourceGroups/rg-test/providers/Microsoft.Network/networkInterfaces/nic-test"
    }
  }
  mock_resource "azurerm_linux_virtual_machine" {
    defaults = {
      id = "/subscriptions/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee/resourceGroups/rg-test/providers/Microsoft.Compute/virtualMachines/vm-test"
    }
  }
}

mock_provider "azapi" {}

mock_provider "azurecaf" {
  mock_data "azurecaf_name" {
    defaults = {
      result = "vm-test"
    }
  }
}

variables {
  location            = "northeurope"
  location_short      = "eun"
  client_name         = "test"
  environment         = "test"
  stack               = "ci"
  resource_group_name = "rg-test"
  subnet = {
    id = "/subscriptions/aaaaaaaa-bbbb-cccc-dddd-eeeeeeeeeeee/resourceGroups/rg-test/providers/Microsoft.Network/virtualNetworks/vnet-test/subnets/subnet-test"
  }
  admin_username = "claranet"
  # Throwaway public key, its private key was never kept: the provider only checks that the key decodes
  ssh_public_key                     = "ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABAQCkGtltAkRZCoJKTpCp6rPVw2RoRBo05nBmONweaSmGA7nSlEo/H+mbsMAal8R+03KPzGRFNG9sEFtSstJgNltxlWYzz7FAc9F/417QtE970LbSf0PjIKawStgFq95ceif9FVgYZtIu9xxmIw8Rj7M2mYYIGr+M/gElxkA86oO6PL2TvReW+RjMzjZITM2XogB/B+O+xPbn65EvKP/99NIrQq2MDnZ3OuMG3/xUf/Q+I2V79o3ciAkOaCwyFK5qeXjWgraLAB/3iJVjNfusGba0Htoi4qtg2lP3jX0DthqH5BlLfrZxxPF4Ssv0UzroCBu464MDzB1fk0hn7biahafF test"
  vm_size                            = "Standard_B2als_v2"
  diagnostics_storage_account_name   = "sttest"
  backup_policy                      = null
  azure_monitor_data_collection_rule = null
  monitoring_agent_enabled           = false
  patch_mode                         = "ImageDefault"
}

run "ipv6_disabled_by_default" {
  command = plan

  assert {
    condition     = length(azurerm_network_interface.main.ip_configuration) == 1
    error_message = "Only the IPv4 IP configuration is expected when `private_ipv6` is null."
  }

  # The module leaves the IPv4 version to the provider default, which the mock doesn't apply: `null`, not `IPv4`
  assert {
    condition     = azurerm_network_interface.main.ip_configuration[0].private_ip_address_version != "IPv6" && azurerm_network_interface.main.ip_configuration[0].primary == true
    error_message = "The only IP configuration must be the primary IPv4 one."
  }
}

run "ipv6_dynamic" {
  command = plan

  variables {
    private_ipv6 = "dynamic"
  }

  # `private_ip_address` is Optional and Computed: the mock fills it when the module leaves it null,
  # so the test checks that the keyword is not sent as the address
  assert {
    condition     = length([for config in azurerm_network_interface.main.ip_configuration : config if config.private_ip_address_version == "IPv6" && config.private_ip_address_allocation == "Dynamic" && config.private_ip_address != "dynamic" && config.primary == false]) == 1
    error_message = "A dynamic, non-primary IPv6 IP configuration is expected, without `dynamic` as address."
  }
}

# The keyword is case-insensitive: `Dynamic` is how Azure spells the allocation method
run "ipv6_dynamic_any_case" {
  command = plan

  variables {
    private_ipv6 = "Dynamic"
  }

  assert {
    condition     = length([for config in azurerm_network_interface.main.ip_configuration : config if config.private_ip_address_version == "IPv6" && config.private_ip_address_allocation == "Dynamic" && config.private_ip_address != "Dynamic" && config.primary == false]) == 1
    error_message = "`Dynamic` must give the same dynamic, non-primary IPv6 IP configuration as `dynamic`."
  }
}

run "ipv6_static" {
  command = plan

  variables {
    private_ipv6 = "fdb8:64c9:285::11"
  }

  assert {
    condition     = length([for config in azurerm_network_interface.main.ip_configuration : config if config.private_ip_address_version == "IPv6" && config.private_ip_address_allocation == "Static" && config.private_ip_address == "fdb8:64c9:285::11" && config.primary == false]) == 1
    error_message = "A static, non-primary IPv6 IP configuration with the given address is expected."
  }
}

run "ipv6_static_canonical_form" {
  command = plan

  variables {
    private_ipv6 = "FDB8:64C9:0285:0000::0011"
  }

  assert {
    condition     = length([for config in azurerm_network_interface.main.ip_configuration : config if config.private_ip_address_version == "IPv6" && config.private_ip_address_allocation == "Static" && config.private_ip_address == "fdb8:64c9:285::11"]) == 1
    error_message = "The static IPv6 address must be sent in canonical form, as Azure returns it."
  }
}

run "ipv6_rejects_ipv4" {
  command = plan

  variables {
    private_ipv6 = "10.0.0.10"
  }

  expect_failures = [var.private_ipv6]
}

run "ipv6_rejects_ipv4_mapped" {
  command = plan

  variables {
    private_ipv6 = "::ffff:10.0.0.10"
  }

  expect_failures = [var.private_ipv6]
}

run "ipv6_rejects_cidr" {
  command = plan

  variables {
    private_ipv6 = "fdb8:64c9:285::/64"
  }

  expect_failures = [var.private_ipv6]
}

run "ipv6_rejects_unknown_keyword" {
  command = plan

  variables {
    private_ipv6 = "dynamc"
  }

  expect_failures = [var.private_ipv6]
}
