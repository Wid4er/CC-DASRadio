output "application_subnet_id" {
  value = azurerm_subnet.application.id
}

output "private_subnet_id" {
  value = azurerm_subnet.private.id
}
