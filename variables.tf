# variables.tf
# Declaração das variáveis de entrada do Terraform/OpenTofu para parametrização do projeto.

variable "aws_region" {
  description = "A região da AWS onde a infraestrutura será provisionada."
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "O nome do ambiente de implantação da infraestrutura (ex: dev, staging, production)."
  type        = string
  default     = "production"
}
