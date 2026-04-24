#!/usr/bin/env bash
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
source "$SCRIPT_DIR/scripts/utils.sh"
source "$SCRIPT_DIR/scripts/merge.sh"

TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT
PASS=0; FAIL=0

run_test() {
    local name="$1" result="$2" expected="$3"
    if [ "$result" = "$expected" ]; then
        echo "PASS: $name"; PASS=$((PASS+1))
    else
        echo "FAIL: $name (got '$result', expected '$expected')"; FAIL=$((FAIL+1))
    fi
}

# Test 1: Remote wins for shared keys
echo "=== Test 1: Remote wins for shared keys ==="
cat > "$TEMP_DIR/local.json" << 'EOF'
{"model": "opus", "theme": "dark"}
EOF
cat > "$TEMP_DIR/remote.json" << 'EOF'
{"model": "sonnet", "theme": "light"}
EOF
deep_merge_json "$TEMP_DIR/local.json" "$TEMP_DIR/remote.json" "$TEMP_DIR/merged.json"
run_test "model=sonnet" "$(jq -r '.model' "$TEMP_DIR/merged.json")" "sonnet"
run_test "theme=light" "$(jq -r '.theme' "$TEMP_DIR/merged.json")" "light"

# Test 2: Local-only keys preserved
echo "=== Test 2: Local-only keys preserved ==="
cat > "$TEMP_DIR/local2.json" << 'EOF'
{"model": "opus", "env": {"ANTHROPIC_AUTH_TOKEN": "sk-local", "SETTING": "a"}}
EOF
cat > "$TEMP_DIR/remote2.json" << 'EOF'
{"model": "sonnet", "env": {"SETTING": "b", "NEW_KEY": "new"}}
EOF
deep_merge_json "$TEMP_DIR/local2.json" "$TEMP_DIR/remote2.json" "$TEMP_DIR/merged2.json"
run_test "model=sonnet" "$(jq -r '.model' "$TEMP_DIR/merged2.json")" "sonnet"
run_test "token preserved" "$(jq -r '.env.ANTHROPIC_AUTH_TOKEN' "$TEMP_DIR/merged2.json")" "sk-local"
run_test "setting=b (remote wins)" "$(jq -r '.env.SETTING' "$TEMP_DIR/merged2.json")" "b"
run_test "new key added" "$(jq -r '.env.NEW_KEY' "$TEMP_DIR/merged2.json")" "new"

# Test 3: Remote-only top-level keys added
echo "=== Test 3: Remote-only top-level keys ==="
cat > "$TEMP_DIR/local3.json" << 'EOF'
{"model": "opus", "permissions": {"allow": ["Read"]}}
EOF
cat > "$TEMP_DIR/remote3.json" << 'EOF'
{"model": "sonnet", "hooks": {"enabled": true}}
EOF
deep_merge_json "$TEMP_DIR/local3.json" "$TEMP_DIR/remote3.json" "$TEMP_DIR/merged3.json"
run_test "local permissions kept" "$(jq -r '.permissions.allow[0]' "$TEMP_DIR/merged3.json")" "Read"
run_test "remote hooks added" "$(jq -r '.hooks.enabled' "$TEMP_DIR/merged3.json")" "true"

# Test 4: Arrays replaced entirely by remote
echo "=== Test 4: Arrays replaced by remote ==="
cat > "$TEMP_DIR/local4.json" << 'EOF'
{"tags": ["a", "b"]}
EOF
cat > "$TEMP_DIR/remote4.json" << 'EOF'
{"tags": ["c", "d", "e"]}
EOF
deep_merge_json "$TEMP_DIR/local4.json" "$TEMP_DIR/remote4.json" "$TEMP_DIR/merged4.json"
run_test "array length=3" "$(jq '.tags | length' "$TEMP_DIR/merged4.json")" "3"
run_test "first=c" "$(jq -r '.tags[0]' "$TEMP_DIR/merged4.json")" "c"

# Test 5: Missing local file → copy remote
echo "=== Test 5: Missing local ==="
deep_merge_json "$TEMP_DIR/nonexistent.json" "$TEMP_DIR/remote4.json" "$TEMP_DIR/merged5.json"
run_test "copied remote" "$(jq '.tags | length' "$TEMP_DIR/merged5.json")" "3"

# Test 6: Missing remote file → copy local
echo "=== Test 6: Missing remote ==="
deep_merge_json "$TEMP_DIR/local4.json" "$TEMP_DIR/nonexistent.json" "$TEMP_DIR/merged6.json"
run_test "copied local" "$(jq '.tags | length' "$TEMP_DIR/merged6.json")" "2"

echo ""
echo "Results: $PASS passed, $FAIL failed"
[ "$FAIL" -eq 0 ] || exit 1
