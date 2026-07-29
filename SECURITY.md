# Security policy

## Supported versions

This project is an experimental alpha. Only the latest release receives
security fixes.

## Report a vulnerability

Do not open a public issue containing credentials, tokens, private account
identifiers, configuration files, or sensitive logs. Use GitHub's private
vulnerability reporting feature for this repository.

If private reporting is unavailable, open a public issue containing no
sensitive detail and ask the maintainer for a private contact channel.

## Secret handling

`claude-switcher` stores:

- Requesty API key in `~/.claude/claude-switcher/requesty.token`
- active Claude OAuth credentials in `~/.claude/.credentials.json`
- named OAuth profiles in `~/.claude/credential-profiles/`
- selected Requesty credentials in Claude's `~/.claude/settings.json`
- normalized usage snapshots in
  `~/.claude/claude-switcher/usage-cache/`

Files are created with mode `600` and private directories with mode `700` on
filesystems that support Unix permissions. Secrets are not encrypted at rest.
Protect the operating-system account and disk accordingly.

Bearer tokens are piped into `curl` via stdin config and are not included in
command-line arguments. Network destinations that receive tokens are fixed to
Requesty's configured HTTPS base URL or Claude's fixed HTTPS usage endpoint.

## Trust boundaries

- Claude OAuth files are an undocumented implementation detail of Claude Code.
- Subscription usage uses an undocumented endpoint observed in Claude Code
  2.1.220 and may stop working without notice.
- Requesty catalog contents are treated as untrusted input and exact selected
  IDs are validated before configuration is written.
- Account aliases become filenames and are restricted to a conservative
  character set.
- A per-Claude-home `flock` prevents concurrent mutations.
- This tool cannot protect secrets from processes already running as the same
  operating-system user.

## Before a public release

Maintainers must:

1. publish a clean audited snapshot rather than exposing private development
   history;
2. scan the complete snapshot for secrets and personal identifiers;
3. verify that examples contain synthetic values only;
4. run syntax, ShellCheck, synthetic, Docker, and live smoke tests;
5. record demos only in an isolated home with synthetic display aliases.
