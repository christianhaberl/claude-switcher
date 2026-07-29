# Private state layout

This directory documents the private files used by `claude-switcher`.

The `*.example` files are synthetic templates and are safe to commit. Every
other file below `.claude-switcher/` is ignored by Git. Do not place real
credentials in a tracked example file.

## Actual runtime locations

By default, the script deliberately stores real state outside the repository:

```text
~/.claude/
├── settings.json
├── .credentials.json
├── claude-switcher/
│   ├── requesty.token
│   ├── requesty-models.allowlist
│   ├── settings.baseline.json
│   └── usage-cache/
└── credential-profiles/
    ├── .active-profile
    ├── .previous.credentials.json
    ├── ACCOUNT.credentials.json
    └── ACCOUNT.account.json
```

When `CLAUDE_CONFIG_DIR` is set, that directory replaces `~/.claude`.

## Files

### `requesty.token`

A single line containing the Requesty API key. The script creates it with mode
`600`.

See `requesty.token.example`.

### `settings.baseline.json`

An exact snapshot of Claude Code's settings before an external provider
override was applied. It is restored when switching back to a native Claude
account.

See `settings.baseline.json.example`.

### `requesty-models.allowlist`

Optional private picker configuration with one exact Requesty model or policy
ID per line. See `demo/requesty-models.allowlist.example`.

### `ACCOUNT.credentials.json`

One complete Claude OAuth credential object per named account. `ACCOUNT` is the
email address or alias supplied during setup.

See `account.credentials.json.example`.

### `ACCOUNT.account.json`

The account-specific `oauthAccount` and `userID` fields used by Claude Code's
local UI. The credential profile remains authoritative for authentication.

### `usage-cache/ACCOUNT.json`

A short-lived normalized snapshot of the subscription's usage buckets. It
contains the account alias, percentages, reset timestamps, and model display
names, but no bearer token.

### `.active-profile`

One line containing the name of the currently selected Claude credential
profile.

See `active-profile.example`.

## Why real secrets stay outside the repository

`.gitignore` prevents ordinary accidental staging but is not an access-control
mechanism. Files can still be forced into Git, copied into archives, or synced
by the directory's storage provider. Keeping real OAuth and API credentials in
the Linux home directory provides a separate safety boundary and supports
restrictive Unix permissions.
