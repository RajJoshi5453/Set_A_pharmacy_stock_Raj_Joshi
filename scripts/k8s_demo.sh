#!/usr/bin/env bash
# Controlled rollout demo on a local kind cluster. Run from repo root.
set -euo pipefail
NS=devops-assessment; DEP=pharmacy-stock
EV=evidence; mkdir -p "$EV"

kind create cluster --name devops-assessment 2>&1 | tee "$EV/k8s-01-cluster.txt" || true
docker build -t pharmacy-stock:1.0 .
docker tag pharmacy-stock:1.0 pharmacy-stock:1.1
kind load docker-image pharmacy-stock:1.0 pharmacy-stock:1.1 --name devops-assessment

{
  kubectl apply -f k8s/namespace.yaml
  kubectl apply -f k8s/
  kubectl -n $NS rollout status deploy/$DEP --timeout=90s
  kubectl -n $NS get pods,svc,cm -o wide
} 2>&1 | tee "$EV/k8s-02-deploy-healthy.txt"

{
  echo "# port-forward test"
  kubectl -n $NS port-forward svc/$DEP 8081:80 >/dev/null 2>&1 &
  PF=$!; sleep 3
  curl -si http://127.0.0.1:8081/healthz | head -1
  curl -si http://127.0.0.1:8081/readyz  | head -1
  curl -s  "http://127.0.0.1:8081/api/stock?sku=MED-101"; echo
  kill $PF
} 2>&1 | tee "$EV/k8s-03-port-forward.txt"

{
  echo "# healthy update 1.0 -> 1.1"
  kubectl -n $NS set image deploy/$DEP app=pharmacy-stock:1.1
  kubectl -n $NS annotate deploy/$DEP kubernetes.io/change-cause="update to image 1.1 (healthy)" --overwrite
  kubectl -n $NS rollout status deploy/$DEP --timeout=90s
  kubectl -n $NS rollout history deploy/$DEP
} 2>&1 | tee "$EV/k8s-04-healthy-update.txt"

{
  echo "# BAD rollout: FAIL_MODE=1 (new pods never become Ready)"
  kubectl -n $NS set env deploy/$DEP FAIL_MODE=1
  kubectl -n $NS annotate deploy/$DEP kubernetes.io/change-cause="FAIL_MODE=1 (controlled incident)" --overwrite
  kubectl -n $NS rollout status deploy/$DEP --timeout=45s || echo "rollout status: FAILED/timeout (expected)"
  kubectl -n $NS get pods
  kubectl -n $NS describe pod -l app=$DEP | grep -E "Readiness|Unhealthy|Ready:|Events" || true
  kubectl -n $NS logs deploy/$DEP --tail=10
  kubectl -n $NS rollout history deploy/$DEP
} 2>&1 | tee "$EV/k8s-05-bad-rollout-diagnosis.txt"

{
  echo "# RECOVERY: rollout undo"
  kubectl -n $NS rollout undo deploy/$DEP
  kubectl -n $NS rollout status deploy/$DEP --timeout=90s
  kubectl -n $NS get pods
  kubectl -n $NS get deploy $DEP
  kubectl -n $NS exec deploy/$DEP -- env | grep FAIL_MODE || true
} 2>&1 | tee "$EV/k8s-06-rollback-recovery.txt"

echo "Cleanup: kind delete cluster --name devops-assessment"
