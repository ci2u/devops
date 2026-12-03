variable "prefix" {
  type    = string
  default = "devopslab"
}

variable "location" {
  type    = string
  default = "swedencentral"
}

variable "vm_size" {
  description = "Small and cheap; must be available in the region"
  type        = string
  default     = "Standard_D2ds_v6"
}

variable "admin_username" {
  type    = string
  default = "azureuser"
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/devopslab.pub"
}

variable "allowed_ssh_cidr" {
  description = "Your public IP in CIDR form, e.g. 1.2.3.4/32 - only this IP can SSH"
  type        = string
}

variable "tags" {
  type = map(string)
  default = {
    project     = "aks-devops-lab"
    environment = "lab"
    managed_by  = "terraform"
  }
}
