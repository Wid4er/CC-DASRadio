resource "azurerm_virtual_network" "radio" {
  name                = "${var.name_prefix}-vnet"
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = ["10.42.0.0/16"]
  tags                = var.tags
}

resource "azurerm_subnet" "application" {
  name                            = "application"
  resource_group_name             = var.resource_group_name
  virtual_network_name            = azurerm_virtual_network.radio.name
  address_prefixes                = ["10.42.1.0/24"]
  default_outbound_access_enabled = false
}

# Reserva para una futura separacion de la base de datos. En este hito
# PostgreSQL permanece en la red Docker interna de la unica VM.
resource "azurerm_subnet" "private" {
  name                            = "private"
  resource_group_name             = var.resource_group_name
  virtual_network_name            = azurerm_virtual_network.radio.name
  address_prefixes                = ["10.42.2.0/24"]
  default_outbound_access_enabled = false
}

resource "azurerm_network_security_group" "application" {
  name                = "${var.name_prefix}-application-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  security_rule {
    name                       = "SSHFromAdministrator"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.admin_cidr
    destination_address_prefix = "*"
  }

  dynamic "security_rule" {
    for_each = var.public_web ? [true] : []
    content {
      name                       = "PublicWeb"
      priority                   = 110
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_ranges    = ["80", "443"]
      source_address_prefix      = "*"
      destination_address_prefix = "*"
    }
  }

  security_rule {
    name                       = "DenyOtherInbound"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_network_security_group" "private" {
  name                = "${var.name_prefix}-private-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  security_rule {
    name                       = "DenyInbound"
    priority                   = 4000
    direction                  = "Inbound"
    access                     = "Deny"
    protocol                   = "*"
    source_port_range          = "*"
    destination_port_range     = "*"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "application" {
  subnet_id                 = azurerm_subnet.application.id
  network_security_group_id = azurerm_network_security_group.application.id
}

resource "azurerm_subnet_network_security_group_association" "private" {
  subnet_id                 = azurerm_subnet.private.id
  network_security_group_id = azurerm_network_security_group.private.id
}

resource "azurerm_route_table" "application" {
  name                = "${var.name_prefix}-application-routes"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags
  # Conserva las rutas de sistema de Azure. La IP Standard de la NIC es
  # la salida explicita; no depende del acceso saliente implicito de Azure.
}

resource "azurerm_route_table" "private" {
  name                = "${var.name_prefix}-private-routes"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  route {
    name           = "NoInternet"
    address_prefix = "0.0.0.0/0"
    next_hop_type  = "None"
  }
}

resource "azurerm_subnet_route_table_association" "application" {
  subnet_id      = azurerm_subnet.application.id
  route_table_id = azurerm_route_table.application.id
}

resource "azurerm_subnet_route_table_association" "private" {
  subnet_id      = azurerm_subnet.private.id
  route_table_id = azurerm_route_table.private.id
}
