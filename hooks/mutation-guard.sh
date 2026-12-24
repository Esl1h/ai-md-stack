#!/usr/bin/env bash
# shellcheck shell=bash
# PreToolUse (matcher: Bash). Asks the user before write calls to
# aws/gh/kubectl/helm/terraform and before git force pushes. Setting
# ALLOW_MUTATION in the environment Claude Code starts from turns it off.

set -euo pipefail

hook_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=./_common.sh
source "$hook_dir/_common.sh"

[ -n "${ALLOW_MUTATION:-}" ] && exit 0

payload="$(cat)"
line="$(jq -r '.tool_input.command // empty' <<<"$payload")"
[ -z "$line" ] && exit 0

s='[[:space:]]+'
end='([[:space:]]|$)'

# Prints the <tool> invocations that match <regex>.
hits() {
  invocation "$line" "$1" | grep -E -- "$2" || true # no match is valid
}

aws_verbs='create|delete|remove|terminate|modify|update|put|attach|detach|revoke|authorize|disable|enable|stop|start|reboot|deregister|register|associate|disassociate|tag|untag|reset|restore|purge|cancel|run|invoke|send|publish|import|copy|replace|set|add|change|execute|deploy|rotate|allocate|release'
aws="aws${opts}${s}"
if [ -n "$(hits aws "${aws}[a-z0-9-]+${opts}${s}(${aws_verbs})(-|${end})|${aws}s3${s}(rm|rb|mb|mv)${end}|${aws}s3${s}(cp|sync)${s}[^[:space:]]+${s}s3://")" ]; then
  decide ask "AWS write call."
fi

gh_verbs='create|close|merge|delete|edit|reopen|lock|unlock|archive|unarchive|rename|set|remove|upload|run|rerun|cancel|enable|disable|comment|review|ready|sync|fork|transfer'
api="gh${opts}${s}api"
if [ -n "$(hits gh "gh${opts}${s}[a-z-]+${opts}${s}(${gh_verbs})${end}|${api}[[:space:]].*(-X|--method)[=[:space:]]*(POST|PUT|PATCH|DELETE)")" ]; then
  decide ask "gh write call."
fi

# Fields make `gh api` default to POST. GraphQL always posts, so there only a
# mutation counts, and it sits in a quoted string that invocation() blanks.
with_fields="$(hits gh "${api}[[:space:]](.*[[:space:]])?(-[fF]|--field|--raw-field|--input)" \
  | grep -vE '(-X|--method)[=[:space:]]*GET|api[[:space:]]+graphql' || true)" # no match is valid
if [ -n "$with_fields" ]; then
  decide ask "gh api write call (fields imply POST)."
fi
if [ -n "$(hits gh "${api}${s}graphql")" ] && [[ "$line" =~ mutation ]]; then
  decide ask "gh api GraphQL mutation."
fi

# A dry run changes nothing, so it passes (AGENTS.md asks for `kubectl apply --dry-run=server`).
no_dry_run() { grep -vE -- "--dry-run(=(client|server|true))?${end}" || true; } # no match is valid

if [ -n "$(hits kubectl "kubectl${opts}${s}((apply|delete|replace|patch|scale|autoscale|create|run|set|edit|cordon|uncordon|drain|taint|label|annotate|expose|exec|cp)${end}|rollout${s}(restart|undo|pause|resume)${end})" | no_dry_run)" ]; then
  decide ask "kubectl write call."
fi

if [ -n "$(hits helm "helm${opts}${s}(install|upgrade|uninstall|delete|rollback|push)${end}" | no_dry_run)" ]; then
  decide ask "helm write call."
fi

if [ -n "$(hits terraform "terraform${opts}${s}((apply|destroy|import|taint|untaint)${end}|state${s}(rm|mv|push|replace-provider)${end})")" ]; then
  decide ask "terraform write call."
fi

if [ -n "$(hits git "git${opts}${s}push([[:space:]].*)?[[:space:]](--force|-[dnquv46]*f|\+[^[:space:]])")" ]; then
  decide ask "git force push."
fi

exit 0
