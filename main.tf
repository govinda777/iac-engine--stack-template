# main.tf
# Definição dos recursos da AWS a serem gerenciados pela infraestrutura como código (IaC).
# Como demonstração de validação inicial, criamos um bucket S3 simples e seguro.

# Gerador de sufixo aleatório para garantir a unicidade global do nome do bucket S3.
resource "random_string" "suffix" {
  length  = 8
  special = false
  upper   = false
}

# Definição do Bucket S3 de exemplo para validação da pipeline do iac-engine.
resource "aws_s3_bucket" "sample" {
  # Utiliza um prefixo dinâmico concatenado com um sufixo aleatório para evitar colisão de nomes.
  bucket = "iac-engine-sample-${random_string.suffix.result}"

  # Garante que as tags locais adicionais complementem as default_tags definidas no provedor.
  tags = {
    Name        = "IaC Engine Sample Bucket"
    Purpose     = "Pipeline Validation"
    Description = "Este bucket S3 é apenas um exemplo de validação do iac-engine"
  }
}

# Boas práticas: Bloqueia todo o acesso público ao bucket S3 de exemplo.
resource "aws_s3_bucket_public_access_block" "sample" {
  bucket = aws_s3_bucket.sample.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

# Habilita o versionamento no bucket S3 de exemplo.
resource "aws_s3_bucket_versioning" "sample" {
  bucket = aws_s3_bucket.sample.id
  versioning_configuration {
    status = "Enabled"
  }
}
