#!/bin/bash
# sanitize.sh - Strip sensitive keys/values from JSON files before sync

# Resolve the directory this script lives in
SANITIZE_SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# sanitize_json(input_file, output_file)
# Remove sensitive keys and values from a JSON file using jq.
# Strategy:
#   - Convert glob patterns from sanitize-patterns.json to regex
#   - Walk the JSON tree recursively
#   - Delete keys matching sensitive_key_patterns (unless in safe_keys)
#   - Delete entries whose string values match sensitive_value_patterns
#   - Write cleaned JSON to output
sanitize_json() {
    local input="$1"
    local output="$2"
    local patterns_file="$SANITIZE_SCRIPT_DIR/sanitize-patterns.json"

    if [ ! -f "$patterns_file" ]; then
        echo "ERROR: sanitize-patterns.json not found at $patterns_file" >&2
        return 1
    fi

    if [ ! -f "$input" ]; then
        echo "ERROR: input file not found: $input" >&2
        return 1
    fi

    # Convert glob patterns to regex (anchor with ^ and $, replace * with .*)
    local key_patterns_json
    key_patterns_json=$(jq '[.sensitive_key_patterns[] | gsub("\\*"; ".*") | "^" + . + "$"]' "$patterns_file")

    local value_patterns_json
    value_patterns_json=$(jq '[.sensitive_value_patterns[] | gsub("\\*"; ".*") | "^" + . + "$"]' "$patterns_file")

    local safe_keys_json
    safe_keys_json=$(jq '[.safe_keys[] | gsub("\\*"; ".*") | "^" + . + "$"]' "$patterns_file")

    jq --argjson sk "$key_patterns_json" \
       --argjson sv "$value_patterns_json" \
       --argjson safe "$safe_keys_json" '
    def is_safe: . as $k | ($safe | any(. as $p | $k | test($p; "i")));
    def is_sensitive_key: . as $k | (is_safe | not) and ($sk | any(. as $p | $k | test($p; "i")));
    def is_sensitive_val: . as $v | ($sv | any(. as $p | $v | test($p)));
    def sanitize:
        if type == "object" then
            to_entries
            | map(select(
                (.key | is_sensitive_key | not) and
                (if .value | type == "string" then .value | is_sensitive_val | not else true end)
            ))
            | map(.value |= sanitize)
            | from_entries
        elif type == "array" then map(sanitize)
        else .
        end;
    sanitize
    ' "$input" > "$output"
}

# sanitize_json_preview(input_file)
# List which keys WOULD be removed (for --dry-run display).
# Outputs one key path per line.
sanitize_json_preview() {
    local input="$1"
    local patterns_file="$SANITIZE_SCRIPT_DIR/sanitize-patterns.json"

    if [ ! -f "$patterns_file" ]; then
        echo "ERROR: sanitize-patterns.json not found at $patterns_file" >&2
        return 1
    fi

    if [ ! -f "$input" ]; then
        echo "ERROR: input file not found: $input" >&2
        return 1
    fi

    # Convert glob patterns to regex
    local key_patterns_json
    key_patterns_json=$(jq '[.sensitive_key_patterns[] | gsub("\\*"; ".*") | "^" + . + "$"]' "$patterns_file")

    local value_patterns_json
    value_patterns_json=$(jq '[.sensitive_value_patterns[] | gsub("\\*"; ".*") | "^" + . + "$"]' "$patterns_file")

    local safe_keys_json
    safe_keys_json=$(jq '[.safe_keys[] | gsub("\\*"; ".*") | "^" + . + "$"]' "$patterns_file")

    jq -r --argjson sk "$key_patterns_json" \
          --argjson sv "$value_patterns_json" \
          --argjson safe "$safe_keys_json" '
    def is_safe: . as $k | ($safe | any(. as $p | $k | test($p; "i")));
    def is_sensitive_key: . as $k | (is_safe | not) and ($sk | any(. as $p | $k | test($p; "i")));
    def is_sensitive_val: . as $v | ($sv | any(. as $p | $v | test($p)));
    def find_removed(prefix):
        if type == "object" then
            to_entries[] |
            if (.key | is_sensitive_key) then
                prefix + "." + .key
            elif (.value | type == "string") and (.value | is_sensitive_val) then
                prefix + "." + .key
            else
                .value | find_removed(prefix + "." + .key // prefix)
            end
        elif type == "array" then
            to_entries[] | .value | find_removed(prefix + "[]")
        else
            empty
        end;
    find_removed("")
    ' "$input" 2>/dev/null | sed 's/^\.//'
}
