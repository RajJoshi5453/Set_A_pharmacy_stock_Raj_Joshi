# Pharmacy Stock Availability API - DevOps Assessment (Set A)

Stdlib-only Python API + Docker, Compose, GitHub Actions, Kubernetes (kind), Terraform (local_file).

## Layout
```
app/ tests/ logs/access.log      starter code, tests, log fixture
Dockerfile .dockerignore compose.yaml
.github/workflows/ci.yml
k8s/{namespace,configmap,deployment,service}.yaml
infra/{versions,variables,main,outputs}.tf  dev.tfvars.example
scripts/{analyze_logs,docker_demo,k8s_demo,ci_gate_demo}.sh
evidence/
```

## Prerequisites
Linux/WSL2, Git, Python 3.10+, Docker + Compose, Terraform >= 1.5, kubectl, kind.

## 1. Git
```bash
git init -b main && git add -A && git commit -m "chore: starter kit"
git switch -c feature/devops-assessment
```
Secrets/state are ignored via `.gitignore` (`*.tfstate*`, `.terraform/`, `generated/service.env`, `*.tfvars`, `*.tfplan`).
Verify: `git status --ignored` and `git check-ignore -v generated/service.env`.

## 2. Local tests and log analysis
```bash
python3 -m compileall -q app tests
python3 -m unittest discover -s tests -v
./scripts/analyze_logs.sh logs/access.log     # exit 1 if file missing
```
Routes are counted after stripping query strings; ties are ordered by route name (C locale). Observed fixture result: 24 requests, 4xx=4, 5xx=2 (8.33%), top routes /healthz 8, /api/stock 6, /readyz 5.

## 3. Terraform (generates generated/service.env)
```bash
cd infra
cp dev.tfvars.example dev.tfvars
terraform fmt -check -recursive
terraform init
terraform validate
terraform plan  -var-file=dev.tfvars
terraform apply -var-file=dev.tfvars -auto-approve
cd ..; cat generated/service.env
```
Port validation test: `terraform plan -var port=80` must fail (1024-65535 rule).

## 4. Docker / Compose
```bash
docker compose up --build -d
docker compose ps                    # STATUS healthy
docker exec pharmacy-stock id        # uid=10001 (non-root)
curl -i http://127.0.0.1:8080/healthz
curl -i http://127.0.0.1:8080/readyz
curl -i 'http://127.0.0.1:8080/api/stock?sku=MED-101'
docker compose logs --tail=20
docker compose down --remove-orphans
```
Or run everything: `./scripts/docker_demo.sh`.

## 5. CI (GitHub Actions)
`ci.yml` runs on push + pull_request, `permissions: contents: read`. Job `test` (compileall + unittest) -> job `docker-build` (`needs: test`, tag = first 7 chars of commit SHA, no push). A `terraform-validate` job runs fmt/validate.
Demo of gating: `./scripts/ci_gate_demo.sh` locally, and on GitHub push a branch with a failing test -> `docker-build` shows "skipped".

## 6. Kubernetes (kind)
```bash
./scripts/k8s_demo.sh          # cluster, deploy, port-forward, healthy update, bad rollout, undo
```
Manual equivalent:
```bash
kind create cluster --name devops-assessment
docker build -t pharmacy-stock:1.0 . && docker tag pharmacy-stock:1.0 pharmacy-stock:1.1
kind load docker-image pharmacy-stock:1.0 pharmacy-stock:1.1 --name devops-assessment
kubectl apply -f k8s/
kubectl -n devops-assessment rollout status deploy/pharmacy-stock     # 2/2 Ready
kubectl -n devops-assessment port-forward svc/pharmacy-stock 8081:80
curl -i http://127.0.0.1:8081/readyz
# healthy update
kubectl -n devops-assessment set image deploy/pharmacy-stock app=pharmacy-stock:1.1
# controlled incident
kubectl -n devops-assessment set env deploy/pharmacy-stock FAIL_MODE=1
kubectl -n devops-assessment rollout status deploy/pharmacy-stock --timeout=45s   # times out
kubectl -n devops-assessment get pods ; kubectl -n devops-assessment describe pod -l app=pharmacy-stock
kubectl -n devops-assessment logs deploy/pharmacy-stock
# recovery
kubectl -n devops-assessment rollout undo deploy/pharmacy-stock
kubectl -n devops-assessment rollout status deploy/pharmacy-stock
```
`maxUnavailable: 0` keeps the 2 old healthy Pods serving while the new FAIL_MODE=1 Pod stays NotReady.
Static validation without a cluster: `kubectl apply --dry-run=client -f k8s/`.

## 7. Monitoring and alerting
- 5xx rate from fixture: 2/24 = **8.33%** (both 503s on /readyz and /api/stock at 09:02, i.e. the FAIL_MODE incident).
- Proposed alert: **5xx rate > 5% over 5 min** (warning), **> 20% for 2 min** or any `/readyz` 503 for > 1 min (critical). Also alert when `kubectl get deploy` shows Ready < desired for > 2 min.
- **Readiness failure** (`/readyz` 503): Pod stays Running but is removed from Service endpoints, no traffic, NOT restarted. **Liveness failure** (`/healthz`): kubelet restarts the container.
- Recovery path: rollout status -> get/describe (Readiness probe failed 503) -> logs (503 on /readyz) -> `rollout undo` -> verify 2/2 Ready and /readyz 200.

## 8. Security checks
1. Non-root: image `USER 10001`; k8s `runAsNonRoot`, `allowPrivilegeEscalation: false`, `capabilities.drop: [ALL]`, `readOnlyRootFilesystem: true`, seccomp RuntimeDefault; Compose uses `read_only`, `cap_drop`, `no-new-privileges`.
2. No secrets/state in Git: `.gitignore` + `.dockerignore`; port bound to 127.0.0.1; `contents: read` CI permission.

## 9. Incident runbook (bad release)
1. Detect: `rollout status` hangs / Ready < desired; alert on 5xx or readiness.
2. Diagnose: `get pods`, `describe pod` (Readiness probe failed: 503), `logs`, `rollout history`, check env `FAIL_MODE`.
3. Mitigate: `kubectl rollout undo deploy/pharmacy-stock`.
4. Verify: 2/2 Ready, port-forward `/readyz` = 200, `/api/stock?sku=MED-101` = 32.
5. Follow up: fix config, add a test, document root cause.

## 10. Cleanup
```bash
docker compose down --remove-orphans
kind delete cluster --name devops-assessment
cd infra && terraform destroy -var-file=dev.tfvars -auto-approve
```

## Evidence
See `evidence/00-NOT-EXECUTED.md` for what was and was not run.
