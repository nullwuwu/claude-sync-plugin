#!/usr/bin/env bash
# test-crypto.sh — Tests for age-based encryption functions

set -e

# Skip if age not installed
command -v age &>/dev/null || { echo "SKIP: age not installed"; exit 0; }

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../scripts" && pwd)"

# Setup temp dir with cleanup
TEMP_DIR=$(mktemp -d)
trap "rm -rf $TEMP_DIR" EXIT

# Override config for testing
export CONFIG_DIR="$TEMP_DIR/config"
export CONFIG_FILE="$CONFIG_DIR/sync-config.json"
export BACKUP_DIR="$TEMP_DIR/backups"
mkdir -p "$CONFIG_DIR" "$BACKUP_DIR"

# Initialize empty config
echo '{}' > "$CONFIG_FILE"

source "$SCRIPT_DIR/utils.sh"
source "$SCRIPT_DIR/crypto.sh"

# Override identity file path for testing
AGE_IDENTITY_FILE="$TEMP_DIR/config/age-identity.txt"

PASS=0
FAIL=0

assert_eq() {
    local desc="$1" expected="$2" actual="$3"
    if [ "$expected" = "$actual" ]; then
        echo "  PASS: $desc"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $desc (expected='$expected', actual='$actual')"
        FAIL=$((FAIL + 1))
    fi
}

assert_ok() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "  PASS: $desc"
        PASS=$((PASS + 1))
    else
        echo "  FAIL: $desc (command failed)"
        FAIL=$((FAIL + 1))
    fi
}

assert_fail() {
    local desc="$1"
    shift
    if "$@" >/dev/null 2>&1; then
        echo "  FAIL: $desc (expected failure but succeeded)"
        FAIL=$((FAIL + 1))
    else
        echo "  PASS: $desc"
        PASS=$((PASS + 1))
    fi
}

echo "=== crypto.sh tests ==="
echo ""

# --- Test 1: Setup encryption and round-trip ---
echo "Test 1: Round-trip encrypt/decrypt"

# Setup encryption (generates keypair)
setup_encryption "testpass123"

ORIGINAL_CONTENT="Hello, this is a test bundle with special chars: !@#\$%^&*()"
echo "$ORIGINAL_CONTENT" > "$TEMP_DIR/plaintext.bin"

assert_ok "encrypt_bundle succeeds" encrypt_bundle "$TEMP_DIR/plaintext.bin" "$TEMP_DIR/encrypted.age" "testpass123"
assert_ok "decrypt_bundle succeeds" decrypt_bundle "$TEMP_DIR/encrypted.age" "$TEMP_DIR/decrypted.bin" "testpass123"

DECRYPTED_CONTENT=$(cat "$TEMP_DIR/decrypted.bin")
assert_eq "decrypted content matches original" "$ORIGINAL_CONTENT" "$DECRYPTED_CONTENT"
echo ""

# --- Test 2: Wrong identity fails ---
echo "Test 2: Wrong identity file fails to decrypt"
echo "secret data" > "$TEMP_DIR/secret.bin"
encrypt_bundle "$TEMP_DIR/secret.bin" "$TEMP_DIR/secret.age" ""

# Replace identity with a different keypair
age-keygen 2>/dev/null | grep -v "^Public key:" > "$AGE_IDENTITY_FILE"
assert_fail "decrypt with wrong identity fails" decrypt_bundle "$TEMP_DIR/secret.age" "$TEMP_DIR/secret_out.bin" ""
echo ""

# --- Test 3: is_encryption_enabled reads config ---
echo "Test 3: is_encryption_enabled reads config"

# Write mock config with encryption enabled
cat > "$CONFIG_FILE" << 'EOF'
{
  "github_token": "test",
  "gist_id": "test",
  "encryption": {
    "enabled": true,
    "method": "age-keypair",
    "passphrase_hash": "abc123",
    "age_public_key": "age1test"
  }
}
EOF

assert_ok "is_encryption_enabled returns 0 when true" is_encryption_enabled

# Disable and check
cat > "$CONFIG_FILE" << 'EOF'
{
  "github_token": "test",
  "gist_id": "test",
  "encryption": {
    "enabled": false
  }
}
EOF

assert_fail "is_encryption_enabled returns 1 when false" is_encryption_enabled
echo ""

# --- Test 4: hash_passphrase and verify_passphrase ---
echo "Test 4: hash_passphrase and verify_passphrase"

PASS_PHRASE="my_secure_passphrase"
HASH=$(hash_passphrase "$PASS_PHRASE")
# Hash should be 64-char hex string
HASH_LEN=${#HASH}
assert_eq "hash is 64 chars (SHA-256 hex)" "64" "$HASH_LEN"

# Setup encryption config with this passphrase hash
cat > "$CONFIG_FILE" << EOF
{
  "github_token": "test",
  "gist_id": "test",
  "encryption": {
    "enabled": true,
    "method": "age-keypair",
    "passphrase_hash": "$HASH",
    "age_public_key": "age1test"
  }
}
EOF

assert_ok "verify_passphrase succeeds with correct passphrase" verify_passphrase "$PASS_PHRASE"
assert_fail "verify_passphrase fails with wrong passphrase" verify_passphrase "wrong_passphrase"
echo ""

# --- Summary ---
echo "=== Results: $PASS passed, $FAIL failed ==="
if [ "$FAIL" -gt 0 ]; then
    exit 1
fi
exit 0
