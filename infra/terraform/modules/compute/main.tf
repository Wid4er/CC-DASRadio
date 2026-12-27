resource "azurerm_public_ip" "radio" {
  name                = "${var.name_prefix}-ip"
  location            = var.location
  resource_group_name = var.resource_group_name
  allocation_method   = "Static"
  sku                 = "Standard"
  domain_name_label   = var.public_dns_label != "" ? var.public_dns_label : null
  tags                = var.tags
}

resource "azurerm_network_interface" "radio" {
  name                = "${var.name_prefix}-nic"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  ip_configuration {
    name                          = "application"
    subnet_id                     = var.subnet_id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.radio.id
  }
}

resource "azurerm_linux_virtual_machine" "radio" {
  name                            = "${var.name_prefix}-vm"
  computer_name                   = "dasradio"
  location                        = var.location
  resource_group_name             = var.resource_group_name
  size                            = var.vm_size
  admin_username                  = "dasradio"
  disable_password_authentication = true
  network_interface_ids           = [azurerm_network_interface.radio.id]
  custom_data                     = base64encode(file("${path.module}/cloud-init.yaml"))
  tags                            = var.tags

  admin_ssh_key {
    username   = "dasradio"
    public_key = trimspace(var.ssh_public_key)
  }

  os_disk {
    name                 = "${var.name_prefix}-os"
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
    disk_size_gb         = 32
  }

  source_image_reference {
    publisher = "Canonical"
    offer     = "ubuntu-24_04-lts"
    sku       = "server"
    version   = var.ubuntu_image_version
  }

  boot_diagnostics {}
}
