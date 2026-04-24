---
description: One-command setup for a new device — pulls config, installs everything
allowed-tools: Bash, Read
---

# Bootstrap New Device

One-command setup that handles the entire sync workflow for a fresh device:

1. **Setup** — configures GitHub token and Gist connection (if not already configured)
2. **Pull** — downloads all settings from remote
3. **Restore** — applies configuration to `~/.claude/`
4. **Guidance** — shows what was restored and what needs manual installation (e.g., skills)

## Execute

Run the bootstrap script with any arguments passed through:

```bash
bash $PLUGIN_DIR/scripts/bootstrap.sh
```

### Options

- `--token=<TOKEN>` — pass GitHub token non-interactively (useful for scripted setup)
- `--force` — re-bootstrap even if already configured (merges remote settings)

### Examples

```bash
# Interactive bootstrap (prompts for token)
bash $PLUGIN_DIR/scripts/bootstrap.sh

# Non-interactive with token
bash $PLUGIN_DIR/scripts/bootstrap.sh --token=ghp_xxxxx

# Re-bootstrap on an already-configured device
bash $PLUGIN_DIR/scripts/bootstrap.sh --force
```

## Notes

- Creates a local backup before pulling if settings already exist
- Skills are tracked via manifest — marketplace skills must be reinstalled manually
- Restart Claude Code after bootstrap for changes to take effect

## Other Commands

- `/claude-settings-sync:setup` - Configure GitHub token and Gist
- `/claude-settings-sync:push` - Push local settings to Gist
- `/claude-settings-sync:pull` - Pull settings from Gist
- `/claude-settings-sync:status` - Show sync status
