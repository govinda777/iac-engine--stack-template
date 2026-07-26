.PHONY: help check-aws check-gcp config-aws config-gcp

# Cores para formatação de saídas no terminal
GREEN  := $(shell tput -Txterm setaf 2)
YELLOW := $(shell tput -Txterm setaf 3)
CYAN   := $(shell tput -Txterm setaf 6)
RESET  := $(shell tput -Txterm reset)

# Comando padrão que lista os alvos documentados com uma breve descrição
help: ## Exibe os comandos disponíveis de forma amigável
	@echo "$(CYAN)iac-engine -- Comandos de Setup Automático (Bootstrap)$(RESET)"
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  $(GREEN)%-15s$(RESET) %s\n", $$1, $$2}'

# --- Validações de Dependências e Credenciais das CLIs locais ---

check-aws:
	@command -v aws >/dev/null 2>&1 || { echo "$(YELLOW)[ERRO] AWS CLI não encontrada. Instale-a antes de continuar.$(RESET)"; exit 1; }
	@aws sts get-caller-identity >/dev/null 2>&1 || { echo "$(YELLOW)[ERRO] Você não está autenticado na AWS. Execute 'aws configure' ou exporte suas credenciais.$(RESET)"; exit 1; }

check-gcp:
	@command -v gcloud >/dev/null 2>&1 || { echo "$(YELLOW)[ERRO] Google Cloud SDK (gcloud) não encontrado. Instale-o antes de continuar.$(RESET)"; exit 1; }
	@gcloud auth list --filter=status:ACTIVE --format="value(account)" | grep -q . || { echo "$(YELLOW)[ERRO] Você não está autenticado no GCP. Execute 'gcloud auth login'.$(RESET)"; exit 1; }

# --- Comandos Principais para Setup de Nuvem ---

config-aws: check-aws ## Configura OIDC, IAM Role e S3 Bucket para AWS de forma automática e interativa
	@echo "$(CYAN)=================================================="
	@echo "🚀 Iniciando Setup de Bootstrapping AWS para OIDC"
	@echo "==================================================$(RESET)"
	@read -p "Informe a Organização/Usuário do GitHub: " GH_ORG; \
	read -p "Informe o Nome do Repositório GitHub: " GH_REPO; \
	read -p "Informe a Região AWS (ex: us-east-1): " AWS_REGION; \
	read -p "Nome desejado para o Bucket S3 do Terraform State: " BUCKET_NAME; \
	ROLE_NAME="iac-engine-role-$${GH_REPO}"; \
	ACCOUNT_ID=$$(aws sts get-caller-identity --query "Account" --output text); \
	echo "\n$(YELLOW)--> 1/4 Criando/Verificando Provedor OIDC do GitHub...$(RESET)"; \
	aws iam create-open-id-connect-provider \
		--url "https://token.actions.githubusercontent.com" \
		--client-id-list "sts.amazonaws.com" \
		--thumbprint-list "6938fd4d98bab03faadb97b34396831e3780aea1" 2>/dev/null || echo "Provedor OIDC já existente."; \
	echo "$(YELLOW)--> 2/4 Criando Bucket S3 ($${BUCKET_NAME}) com Versionamento...$(RESET)"; \
	aws s3api create-bucket --bucket $${BUCKET_NAME} --region $${AWS_REGION} $$( [ "$${AWS_REGION}" != "us-east-1" ] && echo "--create-bucket-configuration LocationConstraint=$${AWS_REGION}" ); \
	aws s3api put-bucket-versioning --bucket $${BUCKET_NAME} --versioning-configuration Status=Enabled; \
	echo "$(YELLOW)--> 3/4 Criando IAM Role ($${ROLE_NAME})...$(RESET)"; \
	TRUST_POLICY=$$(cat <<EOF \
	{ \
	  "Version": "2012-10-17", \
	  "Statement": [{ \
	    "Effect": "Allow", \
	    "Principal": { "Federated": "arn:aws:iam::$${ACCOUNT_ID}:oidc-provider/token.actions.githubusercontent.com" }, \
	    "Action": "sts:AssumeRoleWithWebIdentity", \
	    "Condition": { \
	      "StringEquals": { "token.actions.githubusercontent.com:aud": "sts.amazonaws.com" }, \
	      "StringLike": { "token.actions.githubusercontent.com:sub": "repo:$${GH_ORG}/$${GH_REPO}:*" } \
	    } \
	  }] \
	} \
	EOF \
	); \
	aws iam create-role --role-name $${ROLE_NAME} --assume-role-policy-document "$$TRUST_POLICY" 2>/dev/null || echo "Role já existente, atualizando Trust Policy..."; \
	aws iam update-assume-role-policy --role-name $${ROLE_NAME} --policy-document "$$TRUST_POLICY"; \
	aws iam attach-role-policy --role-name $${ROLE_NAME} --policy-arn "arn:aws:iam::aws:policy/PowerUserAccess"; \
	echo "\n$(GREEN)=================================================="; \
	echo "✅ Setup AWS Concluído com Sucesso!"; \
	echo "==================================================$(RESET)"; \
	echo "Adicione o seguinte trecho no seu workflow do GitHub:\n"; \
	echo "$(CYAN)with:"; \
	echo "  aws_role_arn: arn:aws:iam::$${ACCOUNT_ID}:role/$${ROLE_NAME}"; \
	echo "  aws_region: $${AWS_REGION}"; \
	echo "  s3_bucket: $${BUCKET_NAME}$(RESET)\n"

config-gcp: check-gcp ## Configura OIDC (Workload Identity Pool) e GCS Bucket para GCP de forma automática e interativa
	@echo "$(CYAN)=================================================="
	@echo "🚀 Iniciando Setup de Bootstrapping GCP para OIDC"
	@echo "==================================================$(RESET)"
	@read -p "Informe o GCP Project ID: " GCP_PROJECT; \
	read -p "Informe a Organização/Usuário do GitHub: " GH_ORG; \
	read -p "Informe o Nome do Repositório GitHub: " GH_REPO; \
	read -p "Nome desejado para o GCS Bucket do Terraform State: " BUCKET_NAME; \
	POOL_NAME="github-actions-pool"; \
	PROVIDER_NAME="github-actions-provider"; \
	SA_NAME="iac-engine-$${GH_REPO}"; \
	echo "\n$(YELLOW)--> 1/4 Ativando APIs necessárias no GCP...$(RESET)"; \
	gcloud services enable iamcredentials.googleapis.com cloudresourcemanager.googleapis.com --project=$${GCP_PROJECT}; \
	echo "$(YELLOW)--> 2/4 Criando GCS Bucket ($${BUCKET_NAME})...$(RESET)"; \
	gcloud storage buckets create gs://$${BUCKET_NAME} --project=$${GCP_PROJECT} --location=us 2>/dev/null || echo "Bucket já existente."; \
	echo "$(YELLOW)--> 3/4 Configurando Workload Identity Pool e Provider...$(RESET)"; \
	gcloud iam workload-identity-pools create $${POOL_NAME} --location="global" --project=$${GCP_PROJECT} 2>/dev/null || true; \
	gcloud iam workload-identity-pools providers create-oidc $${PROVIDER_NAME} \
		--location="global" \
		--workload-identity-pool=$${POOL_NAME} \
		--issuer-uri="https://token.actions.githubusercontent.com" \
		--attribute-mapping="google.subject=assertion.sub,attribute.actor=assertion.actor,attribute.repository=assertion.repository" \
		--attribute-condition="assertion.repository=='$${GH_ORG}/$${GH_REPO}'" \
		--project=$${GCP_PROJECT} 2>/dev/null || true; \
	echo "$(YELLOW)--> 4/4 Criando Service Account ($${SA_NAME}) e Vinculando OIDC...$(RESET)"; \
	gcloud iam service-accounts create $${SA_NAME} --project=$${GCP_PROJECT} 2>/dev/null || true; \
	SA_EMAIL="$${SA_NAME}@$${GCP_PROJECT}.iam.gserviceaccount.com"; \
	gcloud projects add-iam-policy-binding $${GCP_PROJECT} --member="serviceAccount:$${SA_EMAIL}" --role="roles/editor"; \
	PROJECT_NUMBER=$$(gcloud projects describe $${GCP_PROJECT} --format="value(projectNumber)"); \
	gcloud iam service-accounts add-iam-policy-binding $${SA_EMAIL} \
		--role="roles/iam.workloadIdentityUser" \
		--member="principalSet://iam.googleapis.com/projects/$${PROJECT_NUMBER}/locations/global/workloadIdentityPools/$${POOL_NAME}/attribute.repository/$${GH_ORG}/$${GH_REPO}" \
		--project=$${GCP_PROJECT}; \
	echo "\n$(GREEN)=================================================="; \
	echo "✅ Setup GCP Concluído com Sucesso!"; \
	echo "==================================================$(RESET)"; \
	echo "Adicione o seguinte trecho no seu workflow do GitHub:\n"; \
	echo "$(CYAN)with:"; \
	echo "  workload_identity_provider: projects/$${PROJECT_NUMBER}/locations/global/workloadIdentityPools/$${POOL_NAME}/providers/$${PROVIDER_NAME}"; \
	echo "  service_account: $${SA_EMAIL}"; \
	echo "  gcs_bucket: $${BUCKET_NAME}$(RESET)\n"
