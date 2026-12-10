variable "subscription_id" {
  type = string
}

variable "location" {
  type    = string
  default = "austriaeast"
}

variable "my_ip" {
  type = string
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/zt-lab.pub"
}

variable "vm_size" {
  type    = string
  default = "Standard_B2ats_v2"
}