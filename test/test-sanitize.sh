#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$SCRIPT_DIR/scripts/utils.sh"
source "$SCRIPT_DIR/scripts/sanitize.sh"

TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT
PASS=0; FAIL=0

# Test 1: Strip sensitive keys
echo "=== Test 1: sanitize_json strips sensitive keys ==="
cat > "$TEMP_DIR/settings.json" << 'EOF'
{
  "env": {
    "ANTHROPIC_AUTH_TOKEN": "sk-ant-xxxx",
    "OPENAI_API_KEY": "sk-xxxx",
    "MY_CUSTOM_SETTING": "keep-this",
    "NODE_ENV": "production"
  },
  "model": "opus",
  "apiKey": "secret-key-123",
  "permissions": {"allow": ["Read"]}
}
EOF

sanitize_json "$TEMP_DIR/settings.json" "$TEMP_DIR/sanitized.json"

# Sensitive keys removed
if jq -e '.env.ANTHROPIC_AUTH_TOKEN' "$TEMP_DIR/sanitized.json" &>/dev/null; then
    echo "FAIL: ANTHROPIC_AUTH_TOKEN should be removed"; FAIL=$((FAIL+1))
else
    echo "PASS: ANTHROPIC_AUTH_TOKEN removed"; PASS=$((PASS+1))
fi

if jq -e '.env.OPENAI_API_KEY' "$TEMP_DIR/sanitized.json" &>/dev/null; then
    echo "FAIL: OPENAI_API_KEY should be removed"; FAIL=$((FAIL+1))
else
    echo "PASS: OPENAI_API_KEY removed"; PASS=$((PASS+1))
fi

if jq -e '.apiKey' "$TEMP_DIR/sanitized.json" &>/dev/null; then
    echo "FAIL: apiKey should be removed"; FAIL=$((FAIL+1))
else
    echo "PASS: apiKey removed"; PASS=$((PASS+1))
fi

# Safe keys preserved
MODEL=$(jq -r '.model' "$TEMP_DIR/sanitized.json")
[ "$MODEL" = "opus" ] && { echo "PASS: model preserved"; PASS=$((PASS+1)); } || { echo "FAIL: model lost"; FAIL=$((FAIL+1)); }

CUSTOM=$(jq -r '.env.MY_CUSTOM_SETTING' "$TEMP_DIR/sanitized.json")
[ "$CUSTOM" = "keep-this" ] && { echo "PASS: MY_CUSTOM_SETTING preserved (safe key)"; PASS=$((PASS+1)); } || { echo "FAIL: safe key removed"; FAIL=$((FAIL+1)); }

NODE_ENV=$(jq -r '.env.NODE_ENV' "$TEMP_DIR/sanitized.json")
[ "$NODE_ENV" = "production" ] && { echo "PASS: NODE_ENV preserved (safe key)"; PASS=$((PASS+1)); } || { echo "FAIL: NODE_ENV removed"; FAIL=$((FAIL+1)); }

PERMS=$(jq -r '.permissions.allow[0]' "$TEMP_DIR/sanitized.json")
[ "$PERMS" = "Read" ] && { echo "PASS: permissions preserved"; PASS=$((PASS+1)); } || { echo "FAIL: permissions lost"; FAIL=$((FAIL+1)); }

# Test 2: Value-based detection
echo ""
echo "=== Test 2: sanitize by value pattern ==="
cat > "$TEMP_DIR/val.json" << 'EOF'
{
  "env": {
    "CUSTOM_VAR": "ghp_abc123secret",
    "NORMAL_VAR": "hello-world"
  }
}
EOF

sanitize_json "$TEMP_DIR/val.json" "$TEMP_DIR/val-sanitized.json"

if jq -e '.env.CUSTOM_VAR' "$TEMP_DIR/val-sanitized.json" &>/dev/null; then
    echo "FAIL: ghp_ prefixed value should be removed"; FAIL=$((FAIL+1))
else
    echo "PASS: ghp_ prefixed value removed"; PASS=$((PASS+1))
fi

NORMAL=$(jq -r '.env.NORMAL_VAR' "$TEMP_DIR/val-sanitized.json")
[ "$NORMAL" = "hello-world" ] && { echo "PASS: normal value preserved"; PASS=$((PASS+1)); } || { echo "FAIL: normal value removed"; FAIL=$((FAIL+1)); }

# Test 3: Preview function
echo ""
echo "=== Test 3: sanitize_json_preview ==="
PREVIEW=$(sanitize_json_preview "$TEMP_DIR/settings.json")
echo "$PREVIEW" | grep -q "ANTHROPIC_AUTH_TOKEN" && { echo "PASS: preview lists ANTHROPIC_AUTH_TOKEN"; PASS=$((PASS+1)); } || { echo "FAIL: missing from preview"; FAIL=$((FAIL+1)); }

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
