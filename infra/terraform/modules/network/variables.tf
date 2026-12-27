variable "name_prefix" { type = string }
variable "location" { type = string }
variable "resource_group_name" { type = string }
variable "admin_cidr" { type = string }
variable "tags" { type = map(string) }
variable "public_web" {
  type    = bool
  default = false
}
