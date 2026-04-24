#!/usr/bin/env bash
# crypto.sh — age-based encryption for claude-settings-sync bundles
#
# Uses age keypair encryption for non-interactive operation.
# The passphrase is used as a verification layer (hash stored in config).
# The age identity (private key) is stored locally with restricted permissions.

# Source utils if not already loaded
if [ -z "$CONFIG_FILE" ]; then
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
    source "$SCRIPT_DIR/utils.sh"
fi

# Path to the age identity (private key) file
AGE_IDENTITY_FILE="${CONFIG_DIR:-$HOME/.claude/plugins-config}/age-identity.txt"

# === Encryption Functions ===

# Check if age CLI is available
check_age_installed() {
    if ! command -v age &>/dev/null; then
        log_error "age is not installed."
        log_info "Install age for end-to-end encryption:"
        log_info "  macOS:  brew install age"
        log_info "  Linux:  apt install age"
        log_info "  Other:  https://github.com/FiloSottile/age#installation"
        return 1
    fi
    return 0
}

# Check if encryption is enabled in config
is_encryption_enabled() {
    local enabled
    enabled=$(get_config_value "encryption.enabled")
    if [ "$enabled" = "true" ]; then
        return 0
    fi
    return 1
}

# SHA-256 hash of passphrase for verification (NOT used for encryption)
hash_passphrase() {
    local passphrase="$1"
    printf '%s' "$passphrase" | shasum -a 256 | cut -d' ' -f1
}

# Read stored passphrase hash from config
get_passphrase_hash() {
    get_config_value "encryption.passphrase_hash"
}

# Verify passphrase against stored hash
verify_passphrase() {
    local passphrase="$1"
    local stored_hash
    stored_hash=$(get_passphrase_hash)
    if [ -z "$stored_hash" ]; then
        log_error "No passphrase hash stored in config."
        return 1
    fi
    local input_hash
    input_hash=$(hash_passphrase "$passphrase")
    if [ "$input_hash" = "$stored_hash" ]; then
        return 0
    fi
    return 1
}

# Get the age public key from config
get_age_public_key() {
    get_config_value "encryption.age_public_key"
}

# Encrypt a file using age with the stored public key
encrypt_bundle() {
    local input_file="$1"
    local output_file="$2"
    local passphrase="$3"  # kept for API compatibility / future use

    if ! check_age_installed; then
        return 1
    fi

    local pubkey
    pubkey=$(get_age_public_key)
    if [ -z "$pubkey" ]; then
        log_error "No age public key found in config. Run setup again."
        return 1
    fi

    age -r "$pubkey" -o "$output_file" "$input_file" 2>/dev/null
    return $?
}

# Decrypt a file using age with the stored identity file
decrypt_bundle() {
    local input_file="$1"
    local output_file="$2"
    local passphrase="$3"  # kept for API compatibility / future use

    if ! check_age_installed; then
        return 1
    fi

    if [ ! -f "$AGE_IDENTITY_FILE" ]; then
        log_error "Age identity file not found: $AGE_IDENTITY_FILE"
        log_error "You need the identity file from the device that set up encryption."
        return 1
    fi

    age -d -i "$AGE_IDENTITY_FILE" -o "$output_file" "$input_file" 2>/dev/null
    return $?
}

# Prompt for a new passphrase with confirmation (double entry), min 8 chars
# Outputs passphrase to stdout
prompt_passphrase_new() {
    local passphrase=""
    local confirm=""

    while true; do
        read -sp "Enter new encryption passphrase (min 8 chars): " passphrase >&2
        echo "" >&2

        if [ ${#passphrase} -lt 8 ]; then
            log_error "Passphrase must be at least 8 characters." >&2
            continue
        fi

        read -sp "Confirm passphrase: " confirm >&2
        echo "" >&2

        if [ "$passphrase" != "$confirm" ]; then
            log_error "Passphrases do not match. Try again." >&2
            continue
        fi

        break
    done

    printf '%s' "$passphrase"
}

# Prompt for existing passphrase
# Outputs passphrase to stdout
prompt_passphrase() {
    local passphrase=""
    read -sp "Enter encryption passphrase: " passphrase >&2
    echo "" >&2
    printf '%s' "$passphrase"
}

# Store encryption config and generate age keypair
setup_encryption() {
    local passphrase="$1"
    local phash
    phash=$(hash_passphrase "$passphrase")

    # Generate age keypair
    local keygen_output
    keygen_output=$(age-keygen 2>&1)
    local pubkey
    pubkey=$(echo "$keygen_output" | grep "^Public key:" | sed 's/Public key: //')

    if [ -z "$pubkey" ]; then
        log_error "Failed to generate age keypair."
        return 1
    fi

    # Save identity (private key) file
    ensure_config_dir
    echo "$keygen_output" | grep -v "^Public key:" > "$AGE_IDENTITY_FILE"
    chmod 600 "$AGE_IDENTITY_FILE"

    # Store config values
    set_config_value "encryption.enabled" "true"
    set_config_value "encryption.method" "age-keypair"
    set_config_value "encryption.passphrase_hash" "$phash"
    set_config_value "encryption.age_public_key" "$pubkey"
}

# Disable encryption in config
disable_encryption() {
    set_config_value "encryption.enabled" "false"
}
