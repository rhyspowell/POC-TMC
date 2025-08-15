data "azurerm_client_config" "example" {}

data "azuread_client_config" "example" {}

data "azurerm_virtual_network" "example" {
  name                = var.vnet_name
  resource_group_name = azurerm_resource_group.example.name
}

resource "azuread_application" "example" {
  display_name = var.azuread_application
}

resource "azuread_service_principal" "example" {
  client_id = azuread_application.example.client_id
}

resource "azuread_service_principal_password" "example" {
  service_principal_id = azuread_service_principal.example.object_id
}

data "azuread_service_principal" "redhatopenshift" {
  // This is the Azure Red Hat OpenShift RP service principal id, do NOT delete it
  client_id = "f1dd0a37-89c6-4e07-bcd1-ffd3d43d8875"
}

resource "azurerm_role_assignment" "role_network1" {
  scope                = data.azurerm_virtual_network.example.id
  role_definition_name = "Network Contributor"
  principal_id         = azuread_service_principal.example.object_id
}

resource "azurerm_role_assignment" "role_network2" {
  scope                = data.azurerm_virtual_network.example.id
  role_definition_name = "Network Contributor"
  principal_id         = data.azuread_service_principal.redhatopenshift.object_id
}

resource "azurerm_resource_group" "example" {
  name     = var.resource_group_name
  location = var.location
  tags     = var.tags
}


resource "azurerm_subnet" "main_subnet" {
  name                 = "main_subnet"
  resource_group_name  = azurerm_resource_group.example.name
  virtual_network_name = var.vnet_name
  address_prefixes     = [var.aro_control_subnet_cidr_block]
  service_endpoints    = ["Microsoft.Storage", "Microsoft.ContainerRegistry", "Microsoft.KeyVault"]
}

resource "azurerm_subnet" "worker_subnet" {
  name                 = "worker_subnet"
  resource_group_name  = azurerm_resource_group.example.name
  virtual_network_name = var.vnet_name
  address_prefixes     = [var.aro_machine_subnet_cidr_block]
  service_endpoints    = ["Microsoft.Storage", "Microsoft.ContainerRegistry", "Microsoft.KeyVault"]
}

resource "azurerm_subnet" "private_endpoint" {
  name                                          = "private_endpoints_subnet"
  resource_group_name                           = azurerm_resource_group.example.name
  virtual_network_name                          = var.vnet_name
  address_prefixes                              = [var.aro_private_endpoint_cidr_block]
  private_link_service_network_policies_enabled = true
}

resource "azurerm_redhat_openshift_cluster" "example" {
  name                = var.cluster_name
  location            = azurerm_resource_group.example.location
  resource_group_name = azurerm_resource_group.example.name

  cluster_profile {
    domain  = var.domain
    version = var.aro_version
  }

  network_profile {
    pod_cidr     = var.aro_pod_cidr_block
    service_cidr = var.aro_service_cidr_block
  }

  main_profile {
    vm_size   = var.main_vm_size
    subnet_id = azurerm_subnet.main_subnet.id
  }

  api_server_profile {
    visibility = var.api_server_profile
  }

  ingress_profile {
    visibility = var.ingress_profile
  }

  worker_profile {
    vm_size      = var.worker_vm_size
    disk_size_gb = var.worker_disk_size_gb
    node_count   = var.worker_node_count
    subnet_id    = azurerm_subnet.worker_subnet.id
  }

  service_principal {
    client_id     = azuread_application.example.client_id
    client_secret = azuread_service_principal_password.example.value
  }

  depends_on = [
    azurerm_role_assignment.role_network1,
    azurerm_role_assignment.role_network2,
  ]
}

output "console_url" {
  value = azurerm_redhat_openshift_cluster.example.console_url
}

output "api_server_profile" {
  value = azurerm_redhat_openshift_cluster.example.api_server_profile
}
