# Claude Switcher

`claude-switcher` switches Claude Code between named Claude subscription
logins and models or policies routed through Requesty.

```text
Backend
  Claude
> Requesty

Requesty model
  openai/gpt-5.6-sol
> moonshot/kimi-k3
  xai/grok-4.5
```

Run it without arguments for the two-step picker:

```bash
claude-switcher
```

![Claude Switcher demo](demo/claude-switcher-demo.gif)

> [!IMPORTANT]
> This is an experimental Linux/WSL alpha. Claude's credential format and
> internal subscription-usage endpoint are not stable public APIs. Keep
> recoverable backups and read the security notes before using real accounts.

## Features

- interactive backend, account, policy, and model pickers
- direct commands for scripts and Claude Code skills
- reversible Requesty override of Claude Code settings
- named Claude OAuth profiles with atomic switching
- per-subscription 5-hour, weekly, and scoped-model usage in the account picker
- live Requesty catalog validation
- private allowlist for a short curated Requesty picker
- 60-second usage cache and cross-process file locking
- `fzf` UI when installed, numbered menus otherwise

## Requirements

- Linux or WSL
- Bash 5+
- Claude Code
- `jq`, `curl`, and `flock` (usually provided by `util-linux`)
- optional: `fzf`

macOS is not supported in this alpha because the script currently relies on
GNU `stat` and Linux `flock`.

## Install

Clone the repository, then install the single executable:

```bash
mkdir -p "$HOME/.local/bin"
install -m 755 ./claude-switcher "$HOME/.local/bin/claude-switcher"
```

Ensure `$HOME/.local/bin` is on `PATH`, then verify:

```bash
claude-switcher version
claude-switcher help
```

To uninstall, remove only the executable:

```bash
rm "$HOME/.local/bin/claude-switcher"
```

That intentionally leaves profiles, backups, and keys intact. After reviewing
them, the local switcher state can be removed separately from
`~/.claude/claude-switcher/` and `~/.claude/credential-profiles/`.

## Save Claude subscriptions

Log in to a Claude subscription, then save the active login under a name:

```bash
claude-switcher setup max-a
```

Repeat in an isolated OS user, Claude home, or Docker volume for every
subscription. Logging into another account in the same Claude home replaces
the current credentials. Do **not** run `/logout` after saving a profile:
logout revokes the OAuth session and invalidates its saved snapshot.

Credential portability across isolated homes was verified with Claude Code
2.1.220, but Anthropic does not document this storage format as a stable API.
The included Docker environment is useful for isolated onboarding and testing;
see [Clean Docker testing](#clean-docker-testing).

## Use the switcher

Interactive:

```bash
claude-switcher
claude-switcher claude
claude-switcher requesty
```

Direct/non-interactive:

```bash
claude-switcher claude max-a
claude-switcher requesty policy/coding-default
claude-switcher requesty openai/gpt-5.6-sol
```

The selected configuration is read by new Claude Code processes. Current
Claude Code releases may notice settings changes in existing sessions, but
that behavior is controlled by Claude Code and is not guaranteed here.

Inspect state and subscription usage:

```bash
claude-switcher status
claude-switcher claude usage
claude-switcher claude usage --refresh
claude-switcher claude usage --json
```

List live Requesty catalog entries:

```bash
claude-switcher requesty policies
claude-switcher requesty models
claude-switcher requesty choices
```

All three support `--json`. `choices` shows exactly what the interactive picker
will offer.

## Requesty setup and filtering

On first Requesty use, the switcher reads `REQUESTY_API_KEY`, migrates a key
from an already active Requesty override, or prompts without echoing:

```bash
REQUESTY_API_KEY=rk_example claude-switcher requesty policy/coding-default
```

Do not put a real key in shell history. Prefer exporting it from a secret
manager or let the interactive prompt store it.

By default, the Requesty picker shows the account's `policy/` entries. To
curate it, create this private file:

```text
~/.claude/claude-switcher/requesty-models.allowlist
```

Put one exact live catalog ID per line:

```text
policy/coding-default
openai/example-model
```

Blank lines and `#` comments are accepted. Missing catalog IDs are silently
omitted. The file is never read from the project tree. A demo-only example is
in [demo/requesty-models.allowlist.example](demo/requesty-models.allowlist.example).

Equivalent environment filters are available:

```text
REQUESTY_POLICY_ALLOWLIST
REQUESTY_MODEL_ALLOWLIST
```

Both are comma-separated. `REQUESTY_BASE_URL` defaults to
`https://router.requesty.ai`; the Requesty EU router can be selected with:

```bash
REQUESTY_BASE_URL=https://router.eu.requesty.ai claude-switcher requesty
```

## How switching works

On first Requesty activation, the script saves the complete original
`settings.json`. It then pins Claude Code's main, small, background, auto,
context-collapse, and subagent paths to the selected Requesty target, disables
Claude Code's model fallback list, and constrains available models to that
target.

`ANTHROPIC_DEFAULT_FABLE_MODEL` is deliberately removed. Setting it to a custom
target can still cause Claude Code to classify a request as Fable and invoke
its own fallback behavior.

Selecting a native Claude profile:

1. synchronizes refreshed active credentials back into their named profile;
2. restores the exact settings baseline;
3. atomically replaces active credentials and account metadata.

Manual recovery of settings is available with:

```bash
claude-switcher config restore-baseline
```

If settings did not exist before Requesty activation, recovery moves the
generated file into the private state directory instead of deleting it.

## Subscription usage

The account picker queries Claude's OAuth usage endpoint without making a model
request. It displays separate 5-hour, weekly-all, and active scoped-model
buckets; critical scoped usage is marked with `!`.

Usage results are cached for 60 seconds. If refresh fails, the last valid
record is shown as stale; if no valid record exists, usage is shown as unknown.
Change the cache duration with `CLAUDE_USAGE_CACHE_TTL`.

The endpoint used by Claude Code 2.1.220 is internal and undocumented. This
feature is therefore best-effort and deliberately fails closed: unexpected
responses are not trusted and never prevent account switching.

## Private data and threat model

Runtime state lives outside the repository:

```text
~/.claude/.credentials.json
~/.claude/credential-profiles/
~/.claude/claude-switcher/requesty.token
~/.claude/claude-switcher/settings.baseline.json
~/.claude/claude-switcher/usage-cache/
```

OAuth credentials and the Requesty key are plaintext bearer secrets protected
by Unix file permissions, not encryption. While Requesty is active, Claude Code
also requires the Requesty token in `~/.claude/settings.json`. Anyone who can
read those files can use the corresponding accounts.

Tokens are sent to `curl` through standard input rather than command-line
arguments, so they do not appear in the process list. See
[SECURITY.md](SECURITY.md) for disclosure and handling guidance.

## Tests

The synthetic suite never reads real credentials:

```bash
./tests/test.sh
```

It covers baseline restoration, credential synchronization, portable profile
activation, Requesty model validation and filtering, usage parsing/cache
behavior, HTTP failures, malformed JSON, timeouts, secret-safe curl invocation,
and concurrent-switch locking.

### Clean Docker testing

Build a clean Debian/Node image containing Claude Code and the switcher:

```bash
docker compose -f compose.clean-test.yaml build --pull
docker compose -f compose.clean-test.yaml run --rm clean-test \
  /opt/claude-switcher/tests/test.sh
```

Start an interactive isolated environment:

```bash
docker compose -f compose.clean-test.yaml run --rm clean-test
```

The OAuth URL and response code can be copied between the container and a host
browser. The complete test home persists in the named Docker volume but never
enters the image or repository.

Use a distinct Compose project for each real account:

```bash
docker compose -p claude-max-a -f compose.clean-test.yaml run --rm clean-test
docker compose -p claude-max-b -f compose.clean-test.yaml run --rm clean-test
```

Never use `/logout` in those source environments. Delete a disposable test
home only when you intend to revoke/remove its local material:

```bash
docker compose -p claude-max-a -f compose.clean-test.yaml down --volumes
```

## Scope

The alpha supports native Claude subscriptions and Requesty. OpenRouter,
Vercel, Groq, and other gateways are intentionally out of scope until their
Claude Code compatibility and discovery behavior are tested.

## License

[MIT](LICENSE)
