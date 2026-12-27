# Planes simulados: no autentican ni crean recursos en Azure.
mock_provider "azurerm" {
  mock_data "azurerm_client_config" {
    defaults = {
      object_id       = "11111111-1111-1111-1111-111111111111"
      subscription_id = "00000000-0000-0000-0000-000000000000"
      tenant_id       = "22222222-2222-2222-2222-222222222222"
    }
  }
}

variables {
  subscription_id      = "00000000-0000-0000-0000-000000000000"
  admin_cidr           = "203.0.113.10/32"
  ssh_public_key       = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA test-only"
  ubuntu_image_version = "24.04.202612030"
}

run "workload_plan" {
  command = plan
}

run "reject_worldwide_ssh" {
  command = plan
  variables { admin_cidr = "0.0.0.0/0" }
  expect_failures = [var.admin_cidr]
}

run "reject_region_outside_the_eu" {
  command = plan
  variables { location = "switzerlandnorth" }
  expect_failures = [var.location]
}

run "reject_mutable_image" {
  command = plan
  variables { ubuntu_image_version = "latest" }
  expect_failures = [var.ubuntu_image_version]
}

run "network_limits_inbound_and_private_egress" {
  command = plan
  module { source = "./modules/network" }
  variables {
    name_prefix         = "test-h3"
    location            = "spaincentral"
    resource_group_name = "test-h3-rg"
    admin_cidr          = "203.0.113.10/32"
    tags                = {}
  }
  assert {
    condition = length([
      for rule in azurerm_network_security_group.application.security_rule : rule
      if rule.access == "Allow" && rule.direction == "Inbound"
      ]) == 1 && alltrue([
      for rule in azurerm_network_security_group.application.security_rule :
      rule.destination_port_range == "22" && rule.source_address_prefix == "203.0.113.10/32"
      if rule.access == "Allow" && rule.direction == "Inbound"
    ])
    error_message = "La unica entrada permitida debe ser SSH desde la IP del administrador."
  }
  assert {
    condition = (
      !azurerm_subnet.application.default_outbound_access_enabled &&
      !azurerm_subnet.private.default_outbound_access_enabled &&
      anytrue([for route in azurerm_route_table.private.route : route.address_prefix == "0.0.0.0/0" && route.next_hop_type == "None"])
    )
    error_message = "La red privada no debe tener salida a Internet y ninguna subred debe usar salida implicita."
  }
}

run "public_web_exposes_only_http_and_https" {
  command = plan
  module { source = "./modules/network" }
  variables {
    name_prefix         = "test-h5"
    location            = "spaincentral"
    resource_group_name = "test-h5-rg"
    admin_cidr          = "203.0.113.10/32"
    public_web          = true
    tags                = {}
  }
  assert {
    condition = length([
      for rule in azurerm_network_security_group.application.security_rule : rule
      if rule.access == "Allow" && rule.direction == "Inbound" && rule.source_address_prefix == "*"
      ]) == 1 && alltrue([
      for rule in azurerm_network_security_group.application.security_rule :
      rule.protocol == "Tcp" && toset(rule.destination_port_ranges) == toset(["80", "443"])
      if rule.access == "Allow" && rule.direction == "Inbound" && rule.source_address_prefix == "*"
    ])
    error_message = "El modo publico solo debe abrir HTTP y HTTPS al exterior."
  }
}

run "state_has_private_blobs_versioning_and_no_shared_key" {
  command = plan
  module { source = "./bootstrap" }
  variables { storage_account_name = "dasradioh3teststate" }
  assert {
    condition = (
      !azurerm_storage_account.state.allow_nested_items_to_be_public &&
      !azurerm_storage_account.state.shared_access_key_enabled &&
      azurerm_storage_account.state.blob_properties[0].versioning_enabled &&
      azurerm_storage_container.state.container_access_type == "private"
    )
    error_message = "El estado exige contenedor privado, versiones y autenticacion sin Shared Key."
  }
}
