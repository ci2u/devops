# hello-devops – AKS DevOps lab

![CI](https://github.com/ci2u/devops/actions/workflows/ci.yaml/badge.svg)

Sample python web app built as:
- docker image - run locally as container
- docker compose (app + redis as visit counter)
- kubernetes cluster

Build Azure Container Regisry and Azure Kubernetes Services (AKS) with Terraform.

Created CI/CD pipeline for:
- continuous integration (build job: install dependencies, pytest & linter and docker build. Terraform job: terraform fmt and validate)
- continuous delivery (docker build and push into Azure Container Registry)
- continuous deployment (deploy it to existing AKS (kubernetes cluster on azure))

## Architecture
(diagram – see 9.2)

## Tech stack
Python/Flask · Docker · Docker Compose · Kubernetes · Kustomize · Terraform · Azure (ACR, AKS) · GitHub Actions · OIDC

## Pipeline
What happens on a PR vs. on a merge to main (lint → tests → build → terraform checks → publish → deploy).

## Repository layout
app/  infra/  k8s/  .github/workflows/  docs/

## How to run it
Locally (docker compose up) and on Azure (terraform apply → merge to main).

## Security choices
Non-root container, OIDC instead of secrets, least-privilege roles (AcrPush, AcrPull), PR can't deploy.

## Cost
What it costs per day and how you keep it low (Free AKS tier, 1 small node, destroy after each session, AZURE_ENABLED switch).

## Evidence
Located in /docs/evidence/