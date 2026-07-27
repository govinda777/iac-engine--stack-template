# 🚀 iac-engine--stack-template

Este repositório é um **template/starter-kit** oficial para criação e gerenciamento de infraestrutura como código (IaC) na AWS utilizando o **`iac-engine`** (`govinda777/iac-engine`).

Ele permite que você crie novos projetos de infraestrutura do zero em poucos segundos, com uma pipeline de CI/CD robusta, segura, integrada ao GitHub Actions e com autenticação sem senhas baseada em **AWS OIDC (OpenID Connect)**.

---

## 📂 Estrutura do Projeto

Abaixo está a organização dos arquivos incluídos neste template:

* **`.github/workflows/deploy.yml`**: Workflow de CI/CD que integra diretamente o workflow reutilizável central do `iac-engine`. Configurado com gatilhos de `pull_request` (gera prévia/plan) e `push` na branch `main` (efetua deploy/apply).
* **`backend.tf`**: Configuração de backend remoto S3 com o bloco `backend "s3" {}` totalmente **vazio**. O motor `iac-engine` injeta dinamicamente o bucket e a chave do Terraform State na inicialização.
* **`providers.tf`**: Configuração do provedor oficial AWS com versão mínima definida e definição de tags automáticas globais (ex: `Environment`, `ManagedBy`, `Repository`).
* **`main.tf`**: Um recurso AWS simples (um Bucket S3 com versionamento habilitado e bloqueio de acesso público ativo) servindo de exemplo prático e rápido para validar sua esteira.
* **`variables.tf` / `outputs.tf`**: Arquivos organizados seguindo as melhores práticas para modularização do Terraform / OpenTofu.
* **`Makefile`**: Utilitário interativo de automação local para bootstrapping das dependências de OIDC e State S3 na AWS ou no GCP.

---

## ⚡ Como Usar Este Template (Passo a Passo)

### Passo 1: Criar o seu repositório a partir do template
1. No topo desta página no GitHub, clique no botão verde **"Use this template"** > **"Create a new repository"**.
2. Defina o nome do seu novo repositório de infraestrutura e marque-o como público ou privado.
3. Clone o seu novo repositório na sua máquina local.

---

## 🛠️ Onboarding & Configuração da Nuvem (Day 0)

Para que a pipeline do GitHub Actions consiga se comunicar com segurança com a AWS sem necessitar de chaves estáticas ou senhas, você precisa configurar a relação de confiança entre o GitHub e a AWS.

### Opção A: Setup Automatizado via Makefile (Recomendado) 🪄

Se você já possui a AWS CLI instalada e autenticada com permissões de administrador na sua máquina local, o `Makefile` deste repositório automatiza toda a configuração do bootstrapping em segundos!

No seu terminal, dentro da pasta do projeto, execute:
```bash
make config-aws
```
O comando é totalmente interativo e solicitará:
1. **Organização/Usuário do GitHub** (ex: seu usuário ou nome da organização).
2. **Nome do Repositório GitHub** (ex: o repositório que você criou).
3. **Região AWS** onde deseja criar seu bucket de state (ex: `us-east-1`).
4. **Nome único para o Bucket S3** do Terraform State (ex: `meu-projeto-tfstate-12345`).

**O script criará automaticamente para você:**
* O Provedor OIDC do GitHub na sua conta AWS (se não existir).
* O bucket S3 para armazenar o State do Terraform, já com versionamento ativado.
* A IAM Role com a política de confiança OIDC configurada especificamente para o seu repositório do GitHub.
* Ao final, o script retornará os parâmetros prontos para você copiar e colar no arquivo `.github/workflows/deploy.yml`!

---

### Opção B: Guia de Configuração Manual (AWS + GitHub OIDC) 📚

Se preferir fazer a configuração manualmente através do Console da AWS, siga os passos detalhados abaixo:

#### 1. Habilitando o Provedor OIDC na AWS
*(Esse passo é global e precisa ser feito apenas uma vez por conta AWS)*
1. No Console da AWS, busque por **IAM** no menu superior.
2. No menu lateral esquerdo, clique em **Provedores de identidade** (*Identity providers*).
3. Clique em **Adicionar provedor** (*Add provider*).
4. Selecione **OpenID Connect**.
5. Preencha os campos exatamente assim:
   * **URL do provedor:** `https://token.actions.githubusercontent.com` (clique em *Obter impressão digital* ou *Get thumbprint*).
   * **Público-alvo (Audience):** `sts.amazonaws.com`
6. Clique em **Adicionar provedor**.

#### 2. Criando a IAM Role para a Pipeline
1. No console do **IAM**, vá em **Funções** (*Roles*) > **Criar função** (*Create role*).
2. Selecione **Identidade personalizada** (*Custom trust policy*) e cole o JSON abaixo substituindo as variáveis:
```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Federated": "arn:aws:iam::SUA-CONTA-AWS-ID:oidc-provider/token.actions.githubusercontent.com"
      },
      "Action": "sts:AssumeRoleWithWebIdentity",
      "Condition": {
        "StringEquals": {
          "token.actions.githubusercontent.com:aud": "sts.amazonaws.com"
        },
        "StringLike": {
          "token.actions.githubusercontent.com:sub": "repo:SEU-USUARIO-OU-ORG/NOME-DO-SEU-REPOSITORIO:*"
        }
      }
    }
  ]
}
```
3. Clique em **Próximo** (*Next*).
4. **Anexar Políticas de Permissão:** Anexe a política de permissões que sua pipeline precisará. Para fins de testes iniciais ou desenvolvimento, você pode usar a política `PowerUserAccess` ou `AdministratorAccess`. (Lembre-se de restringir em produção!).
5. Dê um nome à Role (exemplo: `iac-engine-role-meu-repo`) e crie-a. Guarde o **ARN da Role** gerado.

#### 3. Criando o Bucket S3 de State
1. No Console AWS, acesse o serviço **S3** e clique em **Criar bucket** (*Create bucket*).
2. Defina um nome globalmente único (ex: `meu-projeto-tfstate-12345`).
3. Escolha a região correspondente (ex: `us-east-1`).
4. Mantenha marcado **"Bloquear todo o acesso público"** (*Block all public access*).
5. Ative a opção **"Versionamento de bucket"** (*Bucket Versioning*).
6. Finalize clicando em **Criar bucket**.

---

## ⚙️ Configuração do Workflow no GitHub

### 1. Atualizar o Workflow `deploy.yml`
Abra o arquivo `.github/workflows/deploy.yml` do seu repositório recém-criado e preencha o bloco `with` com os dados obtidos no passo de Onboarding:

```yaml
    with:
      aws_role_arn: "arn:aws:iam::123456789012:role/iac-engine-role-meu-repo" # <- Seu ARN da IAM Role
      aws_region: "us-east-1"                                                  # <- Sua região da AWS
      s3_bucket: "meu-projeto-tfstate-12345"                                   # <- Nome do bucket S3 do State
      environment: "production"                                                # <- Ambiente de deploy
```

> 💡 **Nota de Segurança:** O workflow é pré-configurado com a permissão `id-token: write`. Ela é estritamente obrigatória para permitir que o GitHub Actions gere o token JWT temporário confiado pela AWS.

### 2. Ativar Permissões de Leitura e Escrita do Workflow
Para que as Pull Requests e a geração de status da esteira funcionem adequadamente:
1. No seu repositório no GitHub, acesse **Settings** > **Actions** > **General**.
2. Role até a seção **Workflow permissions**.
3. Selecione a opção **Read and write permissions** (ou garanta que a permissão de submissão de PRs esteja ativa).
4. Clique em **Save**.

---

## 🔄 Fluxo de Trabalho (CI/CD)

Uma vez concluída a configuração inicial, o fluxo de alterações de infraestrutura segue o ciclo de vida moderno de DevOps:

1. **Abrindo uma Pull Request (Preview / Plan):**
   * Ao abrir uma PR em direção à branch `main`, a pipeline central do `iac-engine` é disparada automaticamente.
   * Ela inicializa o backend, valida sintaxe e gera um **`terraform plan`**.
   * O plano detalhado das alterações (recursos que serão adicionados, alterados ou removidos) é postado diretamente como comentário na sua Pull Request para aprovação visual.

2. **Mesclando para a branch `main` (Deploy / Apply):**
   * Ao aprovar e mesclar (merge) a Pull Request na branch `main`, o fluxo executa o **`terraform apply`** automaticamente.
   * A nova infraestrutura é provisionada na AWS e o arquivo de estado remoto (`terraform.tfstate`) é atualizado no bucket S3.

---

## 💡 Informações Extras e Alternativas

### Bootstrapping no GCP (Google Cloud)
Este repositório também inclui no `Makefile` a opção automatizada para preparar o seu ambiente do Google Cloud caso decida estender seu uso no futuro:
```bash
make config-gcp
```
Isso habilitará as APIs do IAM necessárias, criará o bucket no Cloud Storage (GCS) e configurará a Workload Identity Federation (GCP OIDC) vinculada ao repositório!

---
Desenvolvido com ❤️ pelo time DevOps de especialistas em Cloud. Dúvidas ou sugestões, abra uma Issue!
