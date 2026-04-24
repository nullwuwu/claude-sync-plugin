#!/usr/bin/env bash
# merge.sh — Deep JSON merge for settings.json
# Strategy: remote wins for shared keys, local-only keys preserved, objects merged recursively

# Deep merge two JSON files.
# Merge semantics:
#   - Objects: recursively merged. Remote wins for keys that exist in both. Local-only keys preserved.
#   - Arrays: remote replaces local entirely (no element-level merge — too complex for settings)
#   - Scalars: remote wins
#
# Args:
#   $1 - local_file   Path to local JSON file
#   $2 - remote_file   Path to remote JSON file
#   $3 - output_file   Path to write merged result
deep_merge_json() {
    local local_file="$1"
    local remote_file="$2"
    local output_file="$3"

    if [ ! -f "$local_file" ]; then
        cp "$remote_file" "$output_file"
        return 0
    fi
    if [ ! -f "$remote_file" ]; then
        cp "$local_file" "$output_file"
        return 0
    fi

    jq -s '
        def deep_merge:
            .[0] as $local | .[1] as $remote |
            if ($local | type) == "object" and ($remote | type) == "object" then
                ($local | keys) as $lk |
                ($remote | keys) as $rk |
                ($lk + $rk | unique) as $all |
                reduce $all[] as $k ({};
                    if ($local | has($k)) and ($remote | has($k)) then
                        . + {($k): ([$local[$k], $remote[$k]] | deep_merge)}
                    elif ($remote | has($k)) then
                        . + {($k): $remote[$k]}
                    else
                        . + {($k): $local[$k]}
                    end
                )
            else
                $remote
            end;
        deep_merge
    ' "$local_file" "$remote_file" > "$output_file"
}

# Show a diff preview of what a deep merge would change.
#
# Args:
#   $1 - local_file   Path to local JSON file
#   $2 - remote_file   Path to remote JSON file
merge_preview() {
    local local_file="$1"
    local remote_file="$2"
    local temp_merged
    temp_merged=$(mktemp)
    deep_merge_json "$local_file" "$remote_file" "$temp_merged"
    diff <(jq -S . "$local_file") <(jq -S . "$temp_merged") || true
    rm -f "$temp_merged"
}
