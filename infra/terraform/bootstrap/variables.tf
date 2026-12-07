variable "subscription_id" {
  type        = string
  description = "Suscripcion de Azure, configurada fuera de Git."
}

variable "location" {
  type    = string
  default = "spaincentral"
  validation {
    condition     = contains(["spaincentral", "germanywestcentral", "belgiumcentral", "denmarkeast"], var.location)
    error_message = "El backend debe permanecer en una region UE permitida."
  }
}

variable "storage_account_name" {
  type        = string
  description = "Nombre globalmente unico: 3-24 letras minusculas y numeros."
  validation {
    condition     = can(regex("^[a-z0-9]{3,24}$", var.storage_account_name))
    error_message = "El nombre requiere 3-24 caracteres alfanumericos en minusculas."
  }
}

variable "name_prefix" {
  type    = string
  default = "dasradio-h3"
}
