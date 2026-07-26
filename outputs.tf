# outputs.tf
# Definição dos valores de saída (outputs) que serão expostos após a aplicação bem-sucedida da infraestrutura.

output "sample_bucket_name" {
  description = "O nome do bucket S3 de exemplo criado para validação da pipeline."
  value       = aws_s3_bucket.sample.id
}

output "sample_bucket_arn" {
  description = "O ARN (Amazon Resource Name) do bucket S3 de exemplo."
  value       = aws_s3_bucket.sample.arn
}
