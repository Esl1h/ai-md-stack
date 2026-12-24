#!/usr/bin/env bash
# shellcheck shell=bash
# PreToolUse (matcher: Bash). Validates `git commit` subjects against the
# Conventional Commits + trailer rules already documented in AGENTS.md.

set -euo pipefail

hook_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./_common.sh
source "$hook_dir/_common.sh"

payload="$(cat)"
line="$(jq -r '.tool_input.command // empty' <<<"$payload")"
[ -z "$line" ] && exit 0

commit="$(invocation "$line" git | grep -E "git${opts}[[:space:]]+commit([[:space:]]|\$)" || true)" # no match: not a commit
[ -z "$commit" ] && exit 0

if grep -qiE '(Co-Authored-By|Signed-off-by|Generated-by|Made-with):' <<<"$line" \
  || grep -qE '[[:space:]](--signoff|-[aeiopqvzn]*s[a-zA-Z]*)([[:space:]]|$)' <<<"$commit"; then
  decide deny "Commit message includes a forbidden trailer (AGENTS.md: no tooling attribution)."
fi

subject=""
message_re="[[:space:]](-[a-zA-Z]*m|--message)[=[:space:]]*(\"([^\"]*)\"|'([^']*)')"
heredoc_re="git[[:space:]].*commit[^;&|]*<<-?[[:space:]]*['\"]?[A-Za-z_]+"
if grep -qE "$heredoc_re" <<<"$line"; then
  subject="$(sed -nE "/$heredoc_re/{n;p;q}" <<<"$line")"
elif [[ "${line#*commit}" =~ $message_re ]]; then
  subject="${BASH_REMATCH[3]}${BASH_REMATCH[4]}"
  subject="${subject%%$'\n'*}"
fi

# No visible subject (editor-based commit, unusual quoting): nothing to validate.
if [ -n "$subject" ]; then
  type_re='^(feat|fix|docs|style|refactor|perf|test|build|ci|chore|revert)(\([a-z0-9_.-]+\))?!?: .+'

  if ! grep -qE "$type_re" <<<"$subject"; then
    decide deny "Commit subject does not follow Conventional Commits (required by AGENTS.md).
Expected: type(scope): imperative description
Got: $subject"
  fi

  if [ "${#subject}" -gt 50 ]; then
    decide deny "Commit subject exceeds 50 characters (AGENTS.md limit): ${#subject} chars.
Got: $subject"
  fi

  if grep -qE '\.[[:space:]]*$' <<<"$subject"; then
    decide deny "Commit subject ends with a period (AGENTS.md forbids trailing period).
Got: $subject"
  fi
fi

# Last, so that asking never hides a rule violation above.
if grep -qE '[[:space:]](--no-verify|-[aeiopqsvz]*n[a-zA-Z]*)([[:space:]]|$)' <<<"$commit"; then
  decide ask "git commit --no-verify skips the checks (AGENTS.md: needs justification)."
fi

exit 0
