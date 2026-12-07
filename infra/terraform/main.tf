locals {
  tags = {
    project    = "cc-dasradio"
    milestone  = "hito-3"
    managed_by = "terraform"
    reconciler = "desired"
  }
}

resource "azurerm_resource_group" "workload" {
  name     = "${var.name_prefix}-rg"
  location = var.location
  tags     = local.tags
}

module "network" {
  source              = "./modules/network"
  name_prefix         = var.name_prefix
  location            = var.location
  resource_group_name = azurerm_resource_group.workload.name
  admin_cidr          = var.admin_cidr
  tags                = local.tags
}

module "compute" {
  source               = "./modules/compute"
  name_prefix          = var.name_prefix
  location             = var.location
  resource_group_name  = azurerm_resource_group.workload.name
  subnet_id            = module.network.application_subnet_id
  ssh_public_key       = var.ssh_public_key
  vm_size              = var.vm_size
  ubuntu_image_version = var.ubuntu_image_version
  tags                 = local.tags

  depends_on = [module.network]
}

module "persistence" {
  source              = "./modules/persistence"
  name_prefix         = var.name_prefix
  location            = var.location
  resource_group_name = azurerm_resource_group.workload.name
  virtual_machine_id  = module.compute.virtual_machine_id
  tags                = local.tags
}
