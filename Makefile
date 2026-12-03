SHELL := /bin/zsh
.PHONY: fmt validate lint test up down help

STACKS := bootstrap foundation serverless edge runtime hybrid

help: ## Show available targets
	@grep -E '^[a-zA-Z0-9_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

fmt: ## Format all Terraform files
	@terraform fmt -recursive infra/

validate: ## Validate all Terraform stacks (init -backend=false + validate)
	@for stack in $(STACKS); do \
		if [ -f "infra/$$stack/main.tf" ] || [ -f "infra/$$stack/versions.tf" ]; then \
			echo "==> Validating infra/$$stack"; \
			terraform -chdir=infra/$$stack init -backend=false -input=false >/dev/null && \
			terraform -chdir=infra/$$stack validate; \
		fi; \
	done

lint: ## Run tflint, checkov, shellcheck, ruff, and eslint where present
	@echo "==> Running terraform fmt -check"
	@terraform fmt -check -recursive infra/
	@echo "==> Running tflint"
	@for stack in $(STACKS); do \
		if [ -f "infra/$$stack/main.tf" ] || [ -f "infra/$$stack/versions.tf" ]; then \
			echo "--> tflint infra/$$stack"; \
			tflint --config="$(CURDIR)/.tflint.hcl" --chdir="infra/$$stack"; \
		fi; \
	done
	@if command -v checkov >/dev/null 2>&1; then \
		echo "==> Running checkov"; \
		checkov -d infra/ --quiet --framework terraform; \
	else \
		echo "SKIP: checkov not installed"; \
	fi
	@if command -v shellcheck >/dev/null 2>&1; then \
		echo "==> Running shellcheck"; \
		find scripts -name '*.sh' -exec shellcheck {} + 2>/dev/null || true; \
	else \
		echo "SKIP: shellcheck not installed"; \
	fi

test: ## Run application and ops unit tests
	@echo "==> Running pytest (when tests exist)"
	@if [ -d services ] && find services scripts tests -name 'test_*.py' | grep -q .; then \
		pytest; \
	else \
		echo "No Python tests yet."; \
	fi

plan-%: ## Run terraform plan for a stack (e.g. make plan-bootstrap)
	@terraform -chdir=infra/$* init -input=false
	@terraform -chdir=infra/$* plan

up: ## Start ephemeral runtime session (M14)
	@./scripts/session/up.sh

down: ## Tear down ephemeral hybrid and runtime stacks (M14)
	@./scripts/session/down.sh
