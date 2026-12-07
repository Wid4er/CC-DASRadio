resource "azurerm_managed_disk" "postgres" {
  name                 = "${var.name_prefix}-postgres"
  location             = var.location
  resource_group_name  = var.resource_group_name
  storage_account_type = "Standard_LRS"
  create_option        = "Empty"
  disk_size_gb         = 32
  tags                 = var.tags
}

resource "azurerm_virtual_machine_data_disk_attachment" "postgres" {
  managed_disk_id    = azurerm_managed_disk.postgres.id
  virtual_machine_id = var.virtual_machine_id
  lun                = 0
  caching            = "ReadWrite"
}
