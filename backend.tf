# backend.tf
# Configuração do backend remoto S3 para o Terraform / OpenTofu.
# IMPORTANTE: O bloco "s3" DEVE ser mantido completamente VAZIO!
# O mecanismo iac-engine irá injetar dinamicamente as configurações do bucket, da chave e do DynamoDB (se configurado)
# via CLI durante a inicialização (terraform init) com base nos parâmetros do workflow do GitHub Actions.

terraform {
  backend "s3" {}
}
