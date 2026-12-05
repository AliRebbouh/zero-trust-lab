resource "azurerm_resource_group" "rg" {
  name     = "rg-zt-lab"
  location = var.location
}