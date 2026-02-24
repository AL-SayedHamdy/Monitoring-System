# Terraform Provider Configuration for VPS Setup

terraform {
  required_version = ">= 1.0"

  required_providers {
    # null provider for managing existing VPS servers via SSH
    null = {
      source  = "hashicorp/null"
      version = "~> 3.2"
    }

    # local provider for file operations
    local = {
      source  = "hashicorp/local"
      version = "~> 2.4"
    }
  }
}

