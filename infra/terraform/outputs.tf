output "resource_group_name" {
  value = azurerm_resource_group.workload.name
}

output "vm_name" {
  value = module.compute.vm_name
}

output "public_ip" {
  value = module.compute.public_ip
}

output "public_web_url" {
  value = var.public_dns_label != "" ? "https://${var.public_dns_label}.${var.location}.cloudapp.azure.com" : null
}

output "ssh_command" {
  description = "Usar una clave privada disponible mediante el proceso autorizado, nunca desde Terraform."
  value       = "ssh dasradio@${module.compute.public_ip}"
}

output "web_tunnel_command" {
  description = "La web de Compose conserva su acceso por loopback; el NSG solo publica SSH desde admin_cidr."
  value       = "ssh -N -L 8080:127.0.0.1:8080 dasradio@${module.compute.public_ip}"
}
