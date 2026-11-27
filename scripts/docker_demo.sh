#!/usr/bin/env bash
# Compose demo; requires generated/service.env (run Terraform first).
set -euo pipefail
EV=evidence; mkdir -p "$EV"
{
  docker compose up --build -d
  sleep 5
  docker compose ps
  docker inspect --format 'health={{.State.Health.Status}}' pharmacy-stock
  docker exec pharmacy-stock id
  curl -si http://127.0.0.1:8080/healthz
  curl -si http://127.0.0.1:8080/readyz
  curl -si 'http://127.0.0.1:8080/api/stock?sku=MED-101'
  curl -si http://127.0.0.1:8080/info
  docker compose logs --tail=20
  docker compose down --remove-orphans
  docker compose ps
} 2>&1 | tee "$EV/docker-compose-run.txt"
