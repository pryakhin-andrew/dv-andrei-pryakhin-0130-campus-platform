.PHONY: venv test lint fmt build up down logs base secrets gh-vars cloud-up kubeconfig cloud-down destroy-all

PREFIX := dv-andrei-pryakhin-0130
REGION := us-east-1
TF_BASE := terraform -chdir=infra/terraform/base
TF_PLATFORM := terraform -chdir=infra/terraform/platform

venv:
	python3.12 -m venv .venv && .venv/bin/pip install -r requirements-dev.txt

test:
	.venv/bin/pytest -q

lint:
	.venv/bin/ruff check . && .venv/bin/ruff format --check .

fmt:
	.venv/bin/ruff format . && .venv/bin/ruff check --fix .

build:
	docker build -t campus-app:dev .

up:
	docker compose up --build -d

down:
	docker compose down

logs:
	docker compose logs -f app

base:
	$(TF_BASE) init && $(TF_BASE) apply

secrets:
	ops/seed-secrets.sh

gh-vars:
	gh variable set AWS_ROLE_ARN --body "$$($(TF_BASE) output -raw github_role_arn)"
	gh variable set ECR_REPOSITORY --body "$$($(TF_BASE) output -raw ecr_repository_url)"

cloud-up:
	$(TF_PLATFORM) init && $(TF_PLATFORM) apply
	$(MAKE) kubeconfig
	gh variable set CLUSTER_UP --body true

kubeconfig:
	aws eks update-kubeconfig --name $(PREFIX)-eks --region $(REGION) --alias $(PREFIX)

cloud-down:
	gh variable set CLUSTER_UP --body false
	kubectl -n $(PREFIX)-prod delete ingress --all --wait --ignore-not-found
	$(TF_PLATFORM) destroy
	for v in $$(aws ec2 describe-volumes --region $(REGION) \
		--filters Name=tag:ebs.csi.aws.com/cluster-name,Values=$(PREFIX)-eks Name=status,Values=available \
		--query 'Volumes[].VolumeId' --output text); do aws ec2 delete-volume --region $(REGION) --volume-id $$v; done

destroy-all: cloud-down
	$(TF_BASE) destroy
