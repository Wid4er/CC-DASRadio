output "virtual_machine_id" {
  value = azurerm_linux_virtual_machine.radio.id
}

output "vm_name" {
  value = azurerm_linux_virtual_machine.radio.name
}

output "public_ip" {
  value = azurerm_public_ip.radio.ip_address
}
