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
Python/Flask · Docker · Docker Compose · Kubernetes · Kustomize · Terraform · Azure (ACR, AKS) · GitHub Actions · OIDC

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

## Repository layout
```
app/                    Sample python app (web app using Flask), DockerFile
infra/                  Terraform (resource group, ACR, AKS)  
k8s/base/               Kubernetes manifests
k8s/overlays/aks/       Kustomize overlay for AKS
.github/workflows/      CI/CD pipeline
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
Non-root container, OIDC instead of secrets, least-privilege roles (AcrPush, AcrPull), PR can't deploy.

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

## Lessons learned
- Initially **OIDC login failed with `AADSTS700213`.** I registered the federated credential subject as `repo:ci2u/devops:ref:refs/heads/main`, but GitHub sends a subject that includes the numeric owner and repo IDs (`repo:ci2u@<id>/devops@<id>:...`). I copied the exact subject from the error into the credential.
- **Testing that CI really fails.** I added an unused import on purpose. The linter turned the pipeline red, and removing the import turned it green again.

## What I would improve next
- **Ingress (NGINX)** instead of a public LoadBalancer IP per service.
- **Remote Terraform state** in Azure Storage, plus the GitHub identity and role assignments managed in Terraform instead of `az` commands.
- **Approval gate before production** deployment.