#!/usr/bin/env bash
set -Eeuo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SWITCHER="$PROJECT_DIR/claude-switcher"
FAKE_BIN="$PROJECT_DIR/tests/fake-bin"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

expect_failure() {
  local label="$1"
  shift
  if "$@" >"$TEST_ROOT/failure.stdout" 2>"$TEST_ROOT/failure.stderr"; then
    printf 'Expected failure: %s\n' "$label" >&2
    exit 1
  fi
}

export CLAUDE_CONFIG_DIR="$TEST_ROOT/.claude"
export CLAUDE_STATE_FILE="$TEST_ROOT/.claude.json"
export PATH="$FAKE_BIN:$PATH"

mkdir -p "$CLAUDE_CONFIG_DIR"
printf '%s\n' '{
  "model": "opus",
  "effortLevel": "high",
  "env": {"KEEP_ME": "yes"}
}' >"$CLAUDE_CONFIG_DIR/settings.json"
printf '%s\n' '{
  "claudeAiOauth": {
    "accessToken": "account-a-token",
    "refreshToken": "account-a-refresh"
  }
}' >"$CLAUDE_CONFIG_DIR/.credentials.json"
chmod 600 "$CLAUDE_CONFIG_DIR/settings.json" "$CLAUDE_CONFIG_DIR/.credentials.json"
printf '%s\n' '{
  "oauthAccount": {
    "emailAddress": "first@example.com",
    "organizationName": "First"
  },
  "userID": "user-first",
  "projects": {"keep": true}
}' >"$CLAUDE_STATE_FILE"
chmod 600 "$CLAUDE_STATE_FILE"
cp "$CLAUDE_CONFIG_DIR/settings.json" "$TEST_ROOT/settings.original.json"

"$SWITCHER" setup "first@example.com" >/dev/null

export REQUESTY_API_KEY="test-requesty-key"
policies="$("$SWITCHER" requesty policies --json)"
jq -e '. == ["policy/gpt", "policy/kimi-eu"]' <<<"$policies" >/dev/null

choices="$(
  REQUESTY_MODEL_ALLOWLIST="xai/grok-4.5,openai/gpt-5.6-sol,missing/model" \
    "$SWITCHER" requesty choices --json
)"
jq -e '. == ["xai/grok-4.5", "openai/gpt-5.6-sol"]' <<<"$choices" >/dev/null

printf '%s\n' \
  'openai/gpt-5.6-sol' \
  'missing/model' \
  'xai/grok-4.5 # trailing comment' \
  >"$CLAUDE_CONFIG_DIR/claude-switcher/requesty-models.allowlist"
file_choices="$("$SWITCHER" requesty choices --json)"
jq -e '. == ["openai/gpt-5.6-sol", "xai/grok-4.5"]' <<<"$file_choices" >/dev/null
rm "$CLAUDE_CONFIG_DIR/claude-switcher/requesty-models.allowlist"

"$SWITCHER" requesty policy/kimi-eu >/dev/null
jq -e '
  .env.ANTHROPIC_MODEL == "policy/kimi-eu"
  and .env.ANTHROPIC_DEFAULT_OPUS_MODEL == "policy/kimi-eu"
  and (.env | has("ANTHROPIC_DEFAULT_FABLE_MODEL") | not)
  and .fallbackModel == []
  and .switchModelsOnFlag == false
  and .availableModels == ["policy/kimi-eu"]
  and .enforceAvailableModels == true
' "$CLAUDE_CONFIG_DIR/settings.json" >/dev/null

"$SWITCHER" requesty openai/gpt-5.6-sol >/dev/null
jq -e '
  .env.ANTHROPIC_MODEL == "openai/gpt-5.6-sol"
  and .availableModels == ["openai/gpt-5.6-sol"]
' "$CLAUDE_CONFIG_DIR/settings.json" >/dev/null

printf '%s\n' '{
  "claudeAiOauth": {
    "accessToken": "account-b-token",
    "refreshToken": "account-b-refresh"
  }
}' >"$CLAUDE_CONFIG_DIR/.credentials.json"
printf '%s\n' '{
  "oauthAccount": {
    "emailAddress": "second@example.com",
    "organizationName": "Second"
  },
  "userID": "user-second",
  "projects": {"keep": true}
}' >"$CLAUDE_STATE_FILE"
"$SWITCHER" setup "second@example.com" >/dev/null

"$SWITCHER" claude "first@example.com" >/dev/null
cmp "$TEST_ROOT/settings.original.json" "$CLAUDE_CONFIG_DIR/settings.json"
jq -e '.claudeAiOauth.accessToken == "account-a-token"' \
  "$CLAUDE_CONFIG_DIR/.credentials.json" >/dev/null
jq -e '
  .oauthAccount.emailAddress == "first@example.com"
  and .userID == "user-first"
  and .projects.keep == true
' "$CLAUDE_STATE_FILE" >/dev/null

printf '%s\n' '{
  "claudeAiOauth": {
    "accessToken": "account-a-refreshed",
    "refreshToken": "account-a-refresh-rotated"
  }
}' >"$CLAUDE_CONFIG_DIR/.credentials.json"
"$SWITCHER" claude "second@example.com" >/dev/null
jq -e '.claudeAiOauth.accessToken == "account-a-refreshed"' \
  "$CLAUDE_CONFIG_DIR/credential-profiles/first@example.com.credentials.json" >/dev/null
jq -e '.claudeAiOauth.accessToken == "account-b-token"' \
  "$CLAUDE_CONFIG_DIR/.credentials.json" >/dev/null
jq -e '
  .oauthAccount.emailAddress == "second@example.com"
  and .userID == "user-second"
  and .projects.keep == true
' "$CLAUDE_STATE_FILE" >/dev/null

status="$("$SWITCHER" status)"
grep -F 'Backend: Claude' <<<"$status" >/dev/null
grep -F 'Account: second@example.com' <<<"$status" >/dev/null

tty_output="$(
  printf '1\n1\n' |
    script -qec "CLAUDE_SWITCHER_NO_FZF=1 '$SWITCHER'" /dev/null
)"
grep -F 'Active: Claude · first@example.com' <<<"$tty_output" >/dev/null

usage="$("$SWITCHER" claude usage --json --refresh)"
jq -e '
  length == 2
  and all(.[];
    .status == "ok"
    and (.limits | any(.kind == "session" and .percent == 12))
    and (.limits | any(.kind == "weekly_all" and .percent == 42))
    and (.limits | any(
      .kind == "weekly_scoped"
      and .percent == 92
      and .severity == "critical"
    ))
  )
' <<<"$usage" >/dev/null
usage_text="$("$SWITCHER" claude usage)"
grep -F '5h 12% · week 42% · Fable 92% !' <<<"$usage_text" >/dev/null
stale_usage="$(
  FAKE_CURL_FAILURE=connection "$SWITCHER" claude usage --json --refresh
)"
jq -e 'all(.[]; .status == "stale")' <<<"$stale_usage" >/dev/null
rm "$CLAUDE_CONFIG_DIR/claude-switcher/usage-cache/first@example.com.json"
mixed_usage="$(
  FAKE_CURL_FAILURE=timeout "$SWITCHER" claude usage --json --refresh
)"
jq -e '
  (map(select(.account == "first@example.com"))[0].status == "unknown")
  and (map(select(.account == "second@example.com"))[0].status == "stale")
' <<<"$mixed_usage" >/dev/null

[[ "$(stat -c %a "$CLAUDE_CONFIG_DIR/claude-switcher/requesty.token")" == 600 ]]
[[ "$(stat -c %a "$CLAUDE_CONFIG_DIR/credential-profiles/first@example.com.credentials.json")" == 600 ]]
[[ "$(stat -c %a "$CLAUDE_CONFIG_DIR/claude-switcher/usage-cache/second@example.com.json")" == 600 ]]
[[ "$(stat -c %a "$CLAUDE_CONFIG_DIR/credential-profiles")" == 700 ]]

FRESH_CLAUDE_DIR="$TEST_ROOT/fresh/.claude"
mkdir -p "$FRESH_CLAUDE_DIR/credential-profiles"
cp "$CLAUDE_CONFIG_DIR/credential-profiles/second@example.com.credentials.json" \
  "$FRESH_CLAUDE_DIR/credential-profiles/"
cp "$CLAUDE_CONFIG_DIR/credential-profiles/second@example.com.account.json" \
  "$FRESH_CLAUDE_DIR/credential-profiles/"
export CLAUDE_CONFIG_DIR="$FRESH_CLAUDE_DIR"
export CLAUDE_STATE_FILE="$TEST_ROOT/fresh/.claude.json"
"$SWITCHER" claude "second@example.com" >/dev/null
jq -e '.claudeAiOauth.accessToken == "account-b-token"' \
  "$CLAUDE_CONFIG_DIR/.credentials.json" >/dev/null
jq -e '
  .oauthAccount.emailAddress == "second@example.com"
  and .userID == "user-second"
' "$CLAUDE_STATE_FILE" >/dev/null

expect_failure "Requesty HTTP 401" \
  env FAKE_CURL_HTTP_CODE=401 "$SWITCHER" requesty models
expect_failure "Requesty HTTP 429" \
  env FAKE_CURL_HTTP_CODE=429 "$SWITCHER" requesty models
expect_failure "Requesty HTTP 500" \
  env FAKE_CURL_HTTP_CODE=500 "$SWITCHER" requesty models
expect_failure "Requesty invalid JSON" \
  env FAKE_CURL_BODY=invalid-json "$SWITCHER" requesty models
expect_failure "Requesty connection failure" \
  env FAKE_CURL_FAILURE=connection "$SWITCHER" requesty models
expect_failure "Requesty timeout" \
  env FAKE_CURL_FAILURE=timeout "$SWITCHER" requesty models
expect_failure "missing Requesty model" \
  "$SWITCHER" requesty missing/model

exec 8>"$CLAUDE_CONFIG_DIR/claude-switcher/switch.lock"
flock -n 8
expect_failure "concurrent switch lock" \
  env CLAUDE_SWITCHER_LOCK_TIMEOUT=0 "$SWITCHER" claude "second@example.com"
flock -u 8
exec 8>&-

printf 'All tests passed.\n'
