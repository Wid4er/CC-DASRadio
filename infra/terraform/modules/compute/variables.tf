variable "name_prefix" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "subnet_id" { type = string }
variable "ssh_public_key" { type = string }
variable "vm_size" { type = string }
variable "ubuntu_image_version" { type = string }
variable "tags" { type = map(string) }
