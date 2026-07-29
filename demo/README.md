# Demo setup

Demo-only secrets and identity mappings belong in `.demo-private/`, which is
ignored by Git. Never record setup, token import, shell history, environment
inspection, or the contents of Claude configuration files.

To curate the Requesty picker, copy the example into the isolated demo user's
Claude directory:

```bash
mkdir -p "$HOME/.claude/claude-switcher"
cp demo/requesty-models.allowlist.example \
  "$HOME/.claude/claude-switcher/requesty-models.allowlist"
chmod 600 "$HOME/.claude/claude-switcher/requesty-models.allowlist"
```

For recordings, store Claude profiles under synthetic display aliases such as:

```text
neo@matrix.example
spock@enterprise.example
mario@mushroom-kingdom.example
```

The recording should contain only:

1. `claude-switcher`
2. the backend picker
3. the anonymized Claude picker with usage summaries
4. the curated Requesty model picker
5. `claude-switcher status`

Do not start Claude Code in the recording: its welcome screen and `/status`
can reveal the actual account identity supplied by Anthropic.

## Guided recording

Mount this directory read-only and run the guided script:

```bash
docker run --rm -it \
  --hostname switchboard \
  -e 'PS1=demo@switchboard:\w\$ ' \
  -v claude-switcher-demo-home-20260730:/home/node \
  -v "$PWD/demo:/demo:ro" \
  claude-switcher-clean-test:latest \
  bash --noprofile --norc /demo/run-demo.sh
```

The script clears the screen between three acts and waits for the presenter:

1. choose Claude and an anonymized subscription;
2. choose Requesty and a catalog-validated model;
3. show the resulting status.
