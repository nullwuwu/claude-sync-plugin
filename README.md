# claude-sync-plugin

Encrypted cross-device sync for Claude Code settings with smart merge and auto-sanitization.

> Forked from [claude-settings-sync](https://github.com/AnthonySu/claude-settings-sync), upgraded with encryption, deep merge, and expanded sync scope.

## Features

- **End-to-end encryption** -- age-based encryption protects your settings in transit and at rest on GitHub
- **Auto-sanitization** -- API keys, tokens, and passwords automatically stripped before sync
- **Smart merge** -- Pull merges settings.json field-by-field, preserving local-only keys
- **Comprehensive sync** -- settings, CLAUDE.md, agents, commands, rules, hooks, plugin config, skills
- **One-command bootstrap** -- Set up a new device with a single command
- **Concurrent protection** -- Lock file prevents conflicting sync operations

## What Gets Synced

| Item | Type | Notes |
|------|------|-------|
| `settings.json` | File | Auto-sanitized (secrets stripped), deep merged on pull |
| `CLAUDE.md` | File | User instructions |
| `agents/` | Directory | Custom agent definitions |
| `commands/` | Directory | Custom slash commands |
| `rules/` | Directory | Coding standards and conventions |
| `hooks/` | Directory | Hook scripts |
| `plugins/known_marketplaces.json` | File | Marketplace sources |
| `plugins/blocklist.json` | File | Disabled plugins |
| `skills/` | Configurable | Manifest-only (default) or full content |

## Quick Start

### New Device

Install the plugin, then run a single command:

```
/claude-settings-sync:bootstrap
```

This handles setup (GitHub token, encryption), pulls your settings, and applies them. Pass `--token=ghp_xxx` for non-interactive use.

### Existing Setup

1. Run `/claude-settings-sync:setup` -- configures your GitHub token, creates a private Gist, and optionally enables encryption
2. Run `/claude-settings-sync:push` -- uploads your settings (encrypted and sanitized)
3. On another device: `/claude-settings-sync:pull` -- downloads and merges settings

## Commands

| Command | Description |
|---------|-------------|
| `/claude-settings-sync:setup` | Configure GitHub token, encryption, and Gist |
| `/claude-settings-sync:push` | Upload settings (encrypted + sanitized) |
| `/claude-settings-sync:pull` | Download and merge settings |
| `/claude-settings-sync:bootstrap` | One-command new device setup |
| `/claude-settings-sync:status` | Show sync status and history |
| `/claude-settings-sync:restore` | Restore from local backup |

### Push Flags

- `--force` -- Skip confirmation
- `--dry-run` -- Preview without uploading
- `--only=items` -- Selective sync (e.g., `--only=commands,CLAUDE.md`)
- `--no-encrypt` -- Skip encryption for this push
- `--include-secrets` -- Don't sanitize secrets (displays a warning)

### Pull Flags

- `--force` -- Skip confirmation
- `--dry-run` -- Preview without downloading
- `--diff` -- Show file-level changes
- `--only=items` -- Selective pull
- `--overwrite` -- Full replace instead of smart merge

Valid items for `--only`: `settings.json`, `CLAUDE.md`, `agents`, `commands`, `rules`, `hooks`, `skills`, `plugins`

## Encryption

Settings are encrypted end-to-end using [age](https://github.com/FiloSottile/age) keypair encryption before upload to GitHub.

**How it works:**
1. During setup, you create a passphrase (min 8 characters) and an age keypair is generated
2. The public key encrypts bundles before push; the private key (identity file) decrypts on pull
3. The passphrase hash is stored in config for verification -- it is not used as the encryption key
4. The identity file is stored at `~/.claude/plugins-config/age-identity.txt` with 600 permissions

**New device:** Copy the `age-identity.txt` file from your original device, or re-run setup with the same passphrase to generate a new keypair (you will need to re-push from the original device).

**Skipping encryption:** Pass `--no-encrypt` on push to upload an unencrypted bundle.

## Secret Sanitization

Before push, `settings.json` is automatically scanned and sensitive values are stripped.

**What gets stripped:**
- Keys matching patterns: `*_TOKEN`, `*_KEY`, `*_SECRET`, `*_PASSWORD`, `apiKey`, `password`, etc.
- Values matching known token formats: `sk-ant-*`, `ghp_*`, `AKIA*`, `xoxb-*`, etc.

**Safe keys** (never stripped): `NODE_ENV`, `PATH`, `EDITOR`, `SHELL`, `HOME`, `USER`, `LANG`, `LC_*`, `TERM`

**Customization:** Edit `scripts/sanitize-patterns.json` to add your own patterns or safe keys.

**Skipping sanitization:** Pass `--include-secrets` on push to disable stripping (a warning is displayed).

## Smart Merge

When pulling `settings.json`, the default behavior is a deep merge rather than a full overwrite:

- **Objects** are merged recursively -- remote wins for shared keys, local-only keys are preserved
- **Arrays** are replaced wholesale (remote wins)
- **Local secrets** remain intact since they were stripped before push

This means pulling won't destroy local-only settings like machine-specific paths or permissions.

To force a full overwrite instead: `pull --overwrite`

## Configuration

Config is stored at `~/.claude/plugins-config/sync-config.json`:

```json
{
  "github_token": "ghp_xxx",
  "gist_id": "abc123...",
  "sync_items": {
    "settings": true,
    "claude_md": true,
    "commands": true,
    "agents": true,
    "skills": true,
    "rules": true,
    "hooks": true,
    "plugins": true,
    "mcp_servers": false
  },
  "skills_sync_mode": "manifest",
  "encryption": {
    "enabled": true,
    "method": "age-keypair",
    "passphrase_hash": "sha256...",
    "age_public_key": "age1..."
  },
  "backup": {
    "keep_local_backups": 5,
    "backup_before_pull": true
  }
}
```

- `skills_sync_mode`: `"manifest"` (default, ~9KB) syncs name/description/source only. Set to `"full"` to sync entire skills directory content.
- `encryption.enabled`: Set to `false` to disable encryption.

## Requirements

- Bash 4+
- `curl`, `jq`, `tar`, `xz`, `base64` (pre-installed on macOS/Linux)
- `age` (optional, for encryption) -- `brew install age` or `apt install age`
- GitHub Personal Access Token with `gist` scope

## Credits

Forked from [AnthonySu/claude-settings-sync](https://github.com/AnthonySu/claude-settings-sync). Major v2.0.0 rewrite adding encryption, sanitization, smart merge, and expanded sync scope.

## License

MIT
