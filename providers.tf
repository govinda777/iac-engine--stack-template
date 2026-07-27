# providers.tf
# Configuração dos Provedores e Restrições de Versão do Terraform / OpenTofu.

terraform {
  # Define a versão mínima do Terraform ou OpenTofu necessária para rodar este código.
  required_version = ">= 1.5.0"

  # Especifica os provedores requeridos e suas respectivas versões.
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.0"
    }
  }
}

# Configuração global do provedor AWS.
provider "aws" {
  region = var.aws_region

  # Tags padrões que serão aplicadas automaticamente a todos os recursos criados por este provedor.
  default_tags {
    tags = {
      Environment = var.environment
      ManagedBy   = "iac-engine"
      Repository  = "iac-engine--stack-template"
    }
  }
}
