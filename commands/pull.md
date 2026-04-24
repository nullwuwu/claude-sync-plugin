---
description: Pull Claude Code settings from GitHub Gist
allowed-tools: Bash, Read, Write
---

# Pull Settings

Download Claude Code settings from the configured GitHub Gist to this device.

## What Gets Pulled

A single compressed bundle containing:

- `settings.json` -> `~/.claude/settings.json` (deep merged by default)
- `CLAUDE.md` -> `~/.claude/CLAUDE.md`
- `skills/` -> `~/.claude/skills/`
- `agents/` -> `~/.claude/agents/`
- `commands/` -> `~/.claude/commands/`
- `rules/` -> `~/.claude/rules/`
- `hooks/` -> `~/.claude/hooks/`
- `plugins/known_marketplaces.json` -> `~/.claude/plugins/known_marketplaces.json`
- `plugins/blocklist.json` -> `~/.claude/plugins/blocklist.json`

## Execute

Run the pull script:

```bash
~/.claude/plugins/marketplaces/claude-settings-sync/scripts/pull.sh
```

### Options

- `--force` - Skip confirmation prompt
- `--dry-run` - Show what would be pulled without actually pulling
- `--diff` - Preview file-level changes before pulling
- `--only=items` - Pull only specific items (comma-separated)
- `--overwrite` - Full replace instead of smart merge (old behavior)

### Selective Pull Examples

```bash
# Pull only commands directory
~/.claude/plugins/marketplaces/claude-settings-sync/scripts/pull.sh --only=commands

# Pull settings.json and CLAUDE.md only
~/.claude/plugins/marketplaces/claude-settings-sync/scripts/pull.sh --only=settings.json,CLAUDE.md

# Preview changes before pulling
~/.claude/plugins/marketplaces/claude-settings-sync/scripts/pull.sh --diff
```

Valid items: `settings.json`, `CLAUDE.md`, `agents`, `commands`, `skills`, `rules`, `hooks`, `plugins`

## Process

1. Fetches gist metadata and bundle info
2. Shows remote bundle details (device, timestamp, size)
3. Creates local backup before pulling
4. Downloads bundle (uses raw_url for large/truncated files)
5. Extracts bundle to `~/.claude/`
6. Updates last sync timestamp

## Smart Merge

By default, `settings.json` is deep merged on pull:
- Objects are merged recursively (remote wins for shared keys, local-only keys preserved)
- Arrays are replaced (remote wins)
- Local secrets remain intact since they were stripped before push

Use `--overwrite` to force a full replace instead of merging.

## Notes

- **Backup**: A backup is always created before pulling
- **Decryption**: If the remote bundle is encrypted, it is automatically decrypted using your local age identity file
- **Restart required**: Restart Claude Code after pulling for changes to take effect
- **Large files**: Bundles >1MB are automatically fetched via raw_url

## Other Commands

- `/claude-settings-sync:setup` - Configure GitHub token and Gist
- `/claude-settings-sync:push` - Push local settings to Gist
- `/claude-settings-sync:status` - Show sync status
