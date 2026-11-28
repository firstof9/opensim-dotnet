#!/usr/bin/env bash
#
# Unit tests for the OpenSim release-resolution logic used by sims/Dockerfile
# and robust/Dockerfile. Exercises the SAME jq / sha256 code path the Dockerfile
# runs at build time, but with a mock GitHub payload and a local file so the
# tests need no network access.
#
# Run locally:  bash tests/test-release-logic.sh
# Run in CI:    bash tests/test-release-logic.sh
set -euo pipefail

PASS=0
FAIL=0

ok()   { echo "  ok:   $1"; PASS=$((PASS + 1)); }
bad()  { echo "  FAIL: $1"; FAIL=$((FAIL + 1)); }

# ---------------------------------------------------------------------------
# 1. jq extracts the LastDotNetBuild.zip asset URL from a release payload.
#    (Same filter the Dockerfile uses at build time.)
# ---------------------------------------------------------------------------
MOCK_JSON='{"tag_name":"v0.9.3","assets":[
  {"name":"LastDotNetBuild.zip","browser_download_url":"https://github.com/opensim/opensim/releases/download/abc123/LastDotNetBuild.zip"},
  {"name":"not-this.zip","browser_download_url":"https://github.com/opensim/opensim/releases/download/abc123/not-this.zip"}
]}'
EXPECTED_URL="https://github.com/opensim/opensim/releases/download/abc123/LastDotNetBuild.zip"
ASSET_URL=$(echo "$MOCK_JSON" | jq -r '.assets[] | select(.name=="LastDotNetBuild.zip") | .browser_download_url')
if [ "$ASSET_URL" = "$EXPECTED_URL" ]; then
  ok "jq resolves LastDotNetBuild.zip browser_download_url"
else
  bad "jq asset URL mismatch (got '$ASSET_URL')"
fi

# ---------------------------------------------------------------------------
# 2. Asset-not-found path: jq yields an empty string, which the Dockerfile
#    treats as an error (the [ -n "$ASSET_URL" ] guard).
# ---------------------------------------------------------------------------
NO_ASSET='{"tag_name":"v0.9.3","assets":[{"name":"wrong.zip","browser_download_url":"https://example.com/wrong.zip"}]}'
MISSING=$(echo "$NO_ASSET" | jq -r '.assets[] | select(.name=="LastDotNetBuild.zip") | .browser_download_url')
if [ -z "$MISSING" ]; then
  ok "jq yields empty string when asset is missing"
else
  bad "expected empty string for missing asset (got '$MISSING')"
fi

# ---------------------------------------------------------------------------
# 3. sha256 verification — matching hash passes (build does not abort).
# ---------------------------------------------------------------------------
TESTFILE="$(mktemp)"
printf 'simulator-build-artifact' > "$TESTFILE"
DOWNLOAD_SHA256="$(sha256sum "$TESTFILE" | awk '{print $1}')"

# Replicate the Dockerfile's guard exactly:
verify_checksum() {
  # $1 = EXPECTED_SHA256 (may be empty), $2 = DOWNLOAD_SHA256
  local expected="$1" got="$2"
  if [ -n "$expected" ] && [ "$got" != "$expected" ]; then
    return 1   # mismatch -> abort
  fi
  return 0
}

if verify_checksum "$DOWNLOAD_SHA256" "$DOWNLOAD_SHA256"; then
  ok "matching sha256 passes verification"
else
  bad "matching sha256 should pass"
fi

# ---------------------------------------------------------------------------
# 4. sha256 verification — mismatched hash fails (build aborts).
# ---------------------------------------------------------------------------
if verify_checksum "deadbeef" "$DOWNLOAD_SHA256"; then
  bad "mismatched sha256 should fail verification"
else
  ok "mismatched sha256 fails verification"
fi

# ---------------------------------------------------------------------------
# 5. sha256 verification — empty EXPECTED_SHA256 skips verification (default).
# ---------------------------------------------------------------------------
if verify_checksum "" "$DOWNLOAD_SHA256"; then
  ok "empty EXPECTED_SHA256 skips verification"
else
  bad "empty EXPECTED_SHA256 should skip verification"
fi

rm -f "$TESTFILE"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ]
