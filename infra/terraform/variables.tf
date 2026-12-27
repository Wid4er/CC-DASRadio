variable "subscription_id" {
  description = "Suscripcion Azure for Students; configurar fuera de Git."
  type        = string
  validation {
    condition     = can(regex("^[0-9a-fA-F-]{36}$", var.subscription_id))
    error_message = "Indica el UUID de la suscripcion."
  }
}

variable "location" {
  description = "Region de la UE permitida por la suscripcion auditada; revisar la politica antes de cambiarla."
  type        = string
  default     = "spaincentral"
  validation {
    condition     = contains(["spaincentral", "germanywestcentral", "belgiumcentral", "denmarkeast"], var.location)
    error_message = "Selecciona una de las regiones UE permitidas por la politica comprobada."
  }
}

variable "name_prefix" {
  description = "Prefijo exclusivo de los recursos de este laboratorio."
  type        = string
  default     = "dasradio-h3"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,18}$", var.name_prefix))
    error_message = "Usa entre 3 y 19 caracteres: minusculas, numeros y guiones."
  }
}

variable "admin_cidr" {
  description = "IPv4 publica del administrador con /32; SSH no se abre a Internet."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "SSH requiere una unica IPv4 publica con mascara /32."
  }
}

variable "public_dns_label" {
  description = "Etiqueta DNS de Azure que habilita el acceso publico HTTP/HTTPS a la web."
  type        = string
  default     = ""
  validation {
    condition     = var.public_dns_label == "" || can(regex("^[a-z][a-z0-9-]{1,61}[a-z0-9]$", var.public_dns_label))
    error_message = "Usa una etiqueta DNS valida de Azure o deja el valor vacio."
  }
}

variable "ssh_public_key" {
  description = "Solo la clave publica SSH; la privada se custodia en GitHub Secrets."
  type        = string
  validation {
    condition     = can(regex("^ssh-(ed25519|rsa) [A-Za-z0-9+/=]+", trimspace(var.ssh_public_key)))
    error_message = "Indica una clave publica OpenSSH ed25519 o RSA."
  }
}

variable "vm_size" {
  description = "Tamano pequeno aprobado para el laboratorio; verificar cuota y disponibilidad antes de aplicar."
  type        = string
  default     = "Standard_B2als_v2"
  validation {
    condition     = contains(["Standard_B2als_v2", "Standard_B2ls_v2"], var.vm_size)
    error_message = "El laboratorio limita el tamano a 2 vCPU y 4 GB; revisar coste antes de ampliarlo."
  }
}

variable "ubuntu_image_version" {
  description = "Version concreta de Canonical:ubuntu-24_04-lts:server; obtenerla en Azure antes del plan."
  type        = string
  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.ubuntu_image_version))
    error_message = "Fija una version numerica de la imagen; no se admite latest."
  }
}
