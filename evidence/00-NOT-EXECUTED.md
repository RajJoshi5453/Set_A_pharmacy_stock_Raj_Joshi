# Verification status (honest statement)

| Area | Status |
|---|---|
| Unit tests, syntax check | EXECUTED - evidence/01 |
| Log analysis + analyze_logs.sh (incl. missing-file exit code) | EXECUTED - evidence/02 |
| CI gate (failing test stops build) | EXECUTED locally by simulation - evidence/03 (real GitHub run: add screenshot) |
| App endpoints + FAIL_MODE=1 (no Docker) | EXECUTED - evidence/04 |
| k8s YAML parses | EXECUTED - evidence/05 |
| Docker build/Compose | NOT EXECUTED in authoring sandbox (no Docker). Run `scripts/docker_demo.sh` -> evidence/docker-compose-run.txt |
| Terraform fmt/init/validate/plan | NOT EXECUTED in authoring sandbox (no Terraform). Run commands in README -> evidence/terraform-*.txt |
| kind rollout / rollback | NOT EXECUTED in authoring sandbox (no kind/kubectl). Run `scripts/k8s_demo.sh` -> evidence/k8s-*.txt |
| GitHub Actions run | NOT EXECUTED (needs push to GitHub) |

Replace the NOT EXECUTED rows with the real outputs once you run them. Do not fabricate results.
