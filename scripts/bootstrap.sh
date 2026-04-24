#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
source "$SCRIPT_DIR/utils.sh"

# Source optional modules if available
[ -f "$SCRIPT_DIR/crypto.sh" ] && source "$SCRIPT_DIR/crypto.sh"
[ -f "$SCRIPT_DIR/merge.sh" ] && source "$SCRIPT_DIR/merge.sh"

log_info "=== Claude Sync Plugin — New Device Bootstrap ==="
echo ""

# Parse args
TOKEN=""
FORCE=false
for arg in "$@"; do
    case "$arg" in
        --token=*) TOKEN="${arg#--token=}" ;;
        --force) FORCE=true ;;
    esac
done

# Step 1: Check if already configured
if config_exists && config_is_valid; then
    if [ "$FORCE" != true ]; then
        log_warn "This device is already configured."
        if [ -t 0 ]; then
            read -p "Re-bootstrap from remote? This will merge remote settings. [y/N]: " confirm
            [ "$confirm" = "y" ] || [ "$confirm" = "Y" ] || { log_info "Aborted."; exit 0; }
        else
            log_error "Already configured. Use --force to re-bootstrap."
            exit 1
        fi
    fi
fi

# Step 2: Run setup if not configured
if ! config_exists || ! config_is_valid; then
    log_info "Step 1/3: Setting up sync connection..."
    echo ""
    if [ -n "$TOKEN" ]; then
        bash "$SCRIPT_DIR/setup.sh" --token="$TOKEN"
    else
        bash "$SCRIPT_DIR/setup.sh"
    fi
    echo ""
fi

# Step 3: Pull everything
log_info "Step 2/3: Pulling configuration from remote..."
bash "$SCRIPT_DIR/pull.sh" --force
echo ""

# Step 4: Show summary
log_info "Step 3/3: Bootstrap summary"
echo ""
log_success "Configuration synced successfully!"
echo ""

# Show what was restored
log_info "Restored items:"
for item in settings.json CLAUDE.md; do
    if [ -f "$CLAUDE_DIR/$item" ]; then
        SIZE=$(du -h "$CLAUDE_DIR/$item" 2>/dev/null | cut -f1 | tr -d ' ')
        log_success "  ✓ $item ($SIZE)"
    fi
done

for dir in agents commands rules hooks skills; do
    if [ -d "$CLAUDE_DIR/$dir" ] && [ "$(ls -A "$CLAUDE_DIR/$dir" 2>/dev/null)" ]; then
        COUNT=$(find "$CLAUDE_DIR/$dir" -type f 2>/dev/null | wc -l | tr -d ' ')
        log_success "  ✓ $dir/ ($COUNT files)"
    fi
done

# Check plugin config
for pf in known_marketplaces.json blocklist.json; do
    if [ -f "$CLAUDE_DIR/plugins/$pf" ]; then
        log_success "  ✓ plugins/$pf"
    fi
done

# Show skills guidance if manifest exists
MANIFEST_FILE="$CLAUDE_DIR/skills-manifest.json"
if [ -f "$MANIFEST_FILE" ] 2>/dev/null; then
    echo ""
    log_info "Skills that may need manual installation:"
    # Check if show_skills_install_guidance exists (from utils.sh)
    if type show_skills_install_guidance &>/dev/null; then
        show_skills_install_guidance "$MANIFEST_FILE"
    else
        # Fallback: just list skill names
        jq -r '.skills[]?.name // empty' "$MANIFEST_FILE" 2>/dev/null | while read -r name; do
            echo "  - $name"
        done
    fi
fi

echo ""
log_success "Bootstrap complete! Restart Claude Code to apply changes."
