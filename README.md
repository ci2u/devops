# hello-devops – AKS DevOps lab

![CI](https://github.com/ci2u/devops/actions/workflows/ci.yaml/badge.svg)

Sample python web app built as:
- docker image - run locally as container
- docker compose (app + redis as visit counter)
- kubernetes cluster

Build Azure Container Registry and Azure Kubernetes Service (AKS) with Terraform.

Created CI/CD pipeline for:
- continuous integration (build job: install dependencies, pytest & linter and docker build. Terraform job: terraform fmt and validate)
- continuous delivery (docker build and push into Azure Container Registry)
- continuous deployment (deploy it to existing AKS (kubernetes cluster on azure))

## Architecture
```mermaid
flowchart LR
    dev[Developer] -->|git push / PR| gh[GitHub]
    subgraph GitHub Actions
        ci[CI: ruff, pytest,<br/>docker build,<br/>terraform validate]
        pub[publish]
        dep[deploy]
        ci --> pub --> dep
    end
    gh --> ci
    pub -->|OIDC login<br/>AcrPush| acr[(Azure Container<br/>Registry)]
    dep -->|OIDC login<br/>kubectl apply -k| aks[AKS cluster]
    acr -->|AcrPull| aks
    user[User] -->|HTTP| lb[Azure Load Balancer] --> aks
    tf[Terraform] -.creates.-> acr
    tf -.creates.-> aks
```

## Tech stack
Python/Flask · Docker · Docker Compose · Kubernetes · Kustomize · Terraform · Ansible · Azure (ACR, AKS) · GitHub Actions · Azure DevOps (Azure Pipelines) · OIDC

## Pipeline
`.github/workflows/ci.yaml` runs on every pull request and on every push to `main`.

| Job | Runs on | What it does |
|---|---|---|
| `build` | PR + main | install dependencies, ruff lint, pytest, docker build |
| `terraform` | PR + main | `terraform fmt -check`, `init -backend=false`, `validate` |
| `publish` | main only | OIDC login to Azure, build image tagged with the commit SHA, push to ACR |
| `deploy` | main only | OIDC login, get AKS credentials, set image tag with Kustomize, `kubectl apply -k`, wait for rollout |

- `build` and `terraform` run in parallel. `publish` runs only if both pass, and `deploy` runs only after `publish`.
- Pull requests run CI only. Nothing is pushed or deployed from a PR.
- `publish` and `deploy` run only when the repo variable `AZURE_ENABLED` is `true`. When the Azure resources are destroyed, I set it to `false`.
- Every image has an immutable tag (the commit SHA), and `/version` in the running app returns the same SHA in order to trace exactly which commit is running.

## Azure DevOps pipeline (Azure Pipelines)
The same CI/CD is also implemented in Azure DevOps in `azure-pipelines.yaml` with the code still hosted on GitHub repository.

| Stage | Runs on | What it does |
|---|---|---|
| `CI` | PR + main | ruff lint, pytest (results published to the **Tests** tab), docker build, Terraform install + `fmt` / `init` / `validate` |
| `Publish` | main only | builds the image tagged with the commit SHA and pushes it to ACR |
| `Deploy` | main only | **waits for manual approval**, then `kubectl apply -k` to AKS and waits for the rollout |

- **Service connection** with *workload identity federation*: passwordless OIDC login to Azure, with no client secret stored.
- **Variable group** `devopslab` (Library) holds `ACR_NAME`, `AKS_NAME`, `AKS_RESOURCE_GROUP` and the `AZURE_ENABLED` switch.
- **Environment `aks-lab` with an approval check**: the Deploy stage pauses until I approve it and the environment keeps a history of what was deployed, when and by whom.
- Builds of pull requests from forks are disabled.
- Only one platform deploys at a time: the `AZURE_ENABLED` switch is set to `true` in either GitHub or Azure DevOps, never both.

## Ansible: configuring a VM
Terraform **provisions** a small Ubuntu VM (`infra-vm/`), and Ansible **configures** it (`ansible/`): Docker, the hello-devops container and nginx as a reverse proxy.

```
Internet ──:80──► nginx ──► 127.0.0.1:8080 ──► hello-devops container
```

| Role | What it does |
|---|---|
| `common` | apt cache, base packages |
| `docker` | installs Docker and the Python Docker SDK, starts the service |
| `app` | copies `app/`, builds the image (only when the code changed), runs the container on `127.0.0.1` only |
| `nginx` | reverse proxy config from a template, validates it with `nginx -t` before reloading |

```bash
cd infra-vm && terraform apply
cd ../ansible
printf "[web]\nvm-devopslab ansible_host=%s\n" "$(terraform -chdir=../infra-vm output -raw public_ip)" > inventory.ini
ansible-playbook site.yml --check --diff   # dry run (whatif)
ansible-playbook site.yml                  # apply configuration
```

## Repository layout
```
app/                    Sample python app (web app using Flask), DockerFile
infra/                  Terraform (resource group, ACR, AKS)
infra-vm/               Terraform: Ubuntu VM, network, NSG
ansible/                Ansible playbook and roles
k8s/base/               Kubernetes manifests
k8s/overlays/aks/       Kustomize overlay for AKS
.github/workflows/      CI/CD pipeline for GitHub Actions
azure-pipelines.yaml    Azure DevOps pipeline (CI → Publish → Deploy)
docs/                   Roadmap and evidence

## How to run it
### Locally (Docker Compose)
```bash
docker compose up --build
curl http://localhost:8080/          # greeting, hostname, visit counter
curl http://localhost:8080/healthz
docker compose down
```

 ### On Azure
```bash
cd infra
terraform init
terraform apply                      # resource group, ACR, AKS, AcrPull role
$(terraform output -raw get_credentials_command)
kubectl get nodes
```
Then set the GitHub repo variables `AZURE_CLIENT_ID`, `AZURE_TENANT_ID`, `AZURE_SUBSCRIPTION_ID`, `ACR_NAME`, `AKS_NAME`, `AKS_RESOURCE_GROUP` and `AZURE_ENABLED=true`. After that, every merge to `main` builds, pushes and deploys automatically:
```bash
kubectl get svc -n hello-devops      # EXTERNAL-IP of the LoadBalancer
curl http://<EXTERNAL-IP>/version    # commit SHA of the last merge
```

### Cleanup
```bash
terraform destroy
gh variable set AZURE_ENABLED --body "false"
```
## Security choices
Non-root container, OIDC instead of secrets (GitHub federated credential and Azure DevOps workload identity federation), least-privilege roles (AcrPush, AcrPull, AKS Cluster User), PRs can't publish or deploy, manual approval before deploying from Azure DevOps

## Cost
The lab is built to be cheap and short-lived:
- Sweden Central Azure region
- AKS **Free** tier (no control plane fee), **1 node** (`Standard_E2bds_v5`)
- ACR **Basic**
- Load Balancer and public IP only while the app is deployed
- Everything is destroyed with `terraform destroy` after each session

## Evidence

[RoadMap](docs/roadmap.md)

[docs/evidence/](docs/evidence/)

![ACR and AKS resources in Azure](docs/evidence/2026-11-26/screenshots/lab06_RG_ACR_AKS.png)

![Pipeline run](docs/evidence/2026-11-30/screenshots/Lab08b_deployWorkflow.png)

![Azure DevOps pipeline: CI, Publish, Deploy](docs/evidence/2026-12-02/screenshots/Lab10_AzureDevopsPipeline.png)

![Approval gate before deploy](docs/evidence/2026-12-02/screenshots/Lab10_AzureDevopsPipeline_ApprovalGate.png)

## Lessons learned
- Initially **OIDC login failed with `AADSTS700213`.** I registered the federated credential subject as `repo:ci2u/devops:ref:refs/heads/main`, but GitHub sends a subject that includes the numeric owner and repo IDs (`repo:ci2u@<id>/devops@<id>:...`). I copied the exact subject from the error into the credential.
- **Testing that CI really fails.** I added an unused import on purpose. The linter turned the pipeline red, and removing the import turned it green again.
- **Azure Pipelines scripts don't stop at the first error.** A multi-line `script:` runs without `set -e`, so a failing command in the middle is ignored and only the last command decides the result. A failing linter could have been hidden by passing tests. I start every script with `set -euo pipefail`. (GitHub Actions uses `bash -e` by default, which is why I hadn't seen this there.)
- **Terraform isn't on the Microsoft-hosted agent.** The first run failed with `terraform: command not found`, so I added an install step from HashiCorp's apt repository.

## What I would improve next
- **Ingress (NGINX)** instead of a public LoadBalancer IP per service.
- **Remote Terraform state** in Azure Storage, plus the GitHub identity and role assignments managed in Terraform instead of `az` commands.