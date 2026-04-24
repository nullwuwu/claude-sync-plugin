---
description: Push local Claude Code settings to GitHub Gist
allowed-tools: Bash, Read
---

# Push Settings

Upload local Claude Code settings to the configured GitHub Gist as a compressed bundle.

## What Gets Synced

All items are bundled into a single compressed archive (tar + xz -9 + base64):

- `~/.claude/settings.json` - Claude Code settings (auto-sanitized)
- `~/.claude/CLAUDE.md` - User instructions
- `~/.claude/skills/` - Custom skills (manifest or full, based on config)
- `~/.claude/agents/` - Custom agents directory
- `~/.claude/commands/` - Custom commands directory
- `~/.claude/rules/` - Coding standards and conventions
- `~/.claude/hooks/` - Hook scripts
- `~/.claude/plugins/known_marketplaces.json` - Marketplace sources
- `~/.claude/plugins/blocklist.json` - Disabled plugins

## Execute

Run the push script:

```bash
~/.claude/plugins/marketplaces/claude-settings-sync/scripts/push.sh
```

### Options

- `--force` - Skip confirmation prompt
- `--dry-run` - Show what would be pushed without actually pushing
- `--only=items` - Push only specific items (comma-separated), merging with remote
- `--no-encrypt` - Skip encryption for this push (even if encryption is enabled)
- `--include-secrets` - Don't sanitize secrets from settings.json (displays a warning)

### Selective Push Examples

```bash
# Push only commands directory
~/.claude/plugins/marketplaces/claude-settings-sync/scripts/push.sh --only=commands

# Push settings.json and CLAUDE.md only
~/.claude/plugins/marketplaces/claude-settings-sync/scripts/push.sh --only=settings.json,CLAUDE.md
```

Valid items: `settings.json`, `CLAUDE.md`, `agents`, `commands`, `skills`, `rules`, `hooks`, `plugins`

**Note**: Selective push merges with existing remote data - other items are preserved.

## Encryption & Sanitization

- **Encryption**: If enabled, the bundle is encrypted with age before upload. Use `--no-encrypt` to skip.
- **Sanitization**: By default, `settings.json` is scanned and sensitive keys/values (API keys, tokens, passwords) are stripped before push. Use `--include-secrets` to disable this (a warning is shown).

## Process

1. Collects all sync items and shows sizes
2. Creates compressed bundle (xz -9 for maximum compression)
3. Creates local backup before pushing
4. Uploads bundle to GitHub Gist
5. Updates last sync timestamp

## Notes

- MCP server configs (`~/.claude.json`) are NOT synced (may contain API keys)
- `settings.local.json` is NOT synced (contains machine-specific permissions)
- Gist maintains version history on GitHub
- Large bundles (>1MB in API response) are handled via raw_url fetch on pull

## Other Commands

- `/claude-settings-sync:setup` - Configure GitHub token and Gist
- `/claude-settings-sync:pull` - Pull settings from Gist
- `/claude-settings-sync:status` - Show sync status
