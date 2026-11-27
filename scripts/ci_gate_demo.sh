#!/usr/bin/env bash
# Local simulation of the CI gate: a failing test must stop the Docker build.
set -u
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; cp -r app tests "$TMP"/
cat > "$TMP/tests/test_forced_failure.py" <<'PY'
import unittest
class Forced(unittest.TestCase):
    def test_fail(self): self.assertEqual(1, 2)
PY
cd "$TMP"
echo "== stage 1: tests (with a deliberately failing test)"
if python3 -m unittest discover -s tests; then
  echo "== stage 2: docker build would run now"
else
  echo "== tests FAILED -> docker build stage SKIPPED (same as 'needs: test' in ci.yml)"
fi
rm -rf "$TMP"
