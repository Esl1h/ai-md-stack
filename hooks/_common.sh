#!/usr/bin/env bash
# shellcheck shell=bash
# Shared helpers, sourced by the other ~/.claude/hooks/*.sh scripts.

# Global flags between a tool and its subcommand (`kubectl -n prod delete`),
# each with an optional value.
# shellcheck disable=SC2034 # used by the scripts that source this file
opts='([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*'

# Prints each `<name> ...` invocation up to the next shell separator, with
# quoted strings blanked, so a guard checks one command's flags and not its
# neighbours' (`git commit ... && git log -n 1`). Wrappers, shell keywords and
# VAR=value prefixes before the name are accepted.
# shortcut: regex on the command text; `bash -c "..."`, `$(...)` inside double
# quotes, aliases and scripts are not seen. Upgrade to a real shell parser if
# that gap starts to matter.
invocation() {
  local prefix='((sudo|env|command|time|xargs|rtk|bypass|proxy|if|then|do|else|!|\{|[A-Za-z_][A-Za-z0-9_]*=[^[:space:];&|]*)[[:space:]]+)*'
  printf '%s' "${1//\\$'\n'/ }" | tr '\n' ';' \
    | sed -E "s/\"(\\\\.|[^\"\\\\])*\"|'[^']*'/\"\"/g" \
    | grep -oE "(^|[;&|(])[[:space:]]*${prefix}$2[[:space:]][^;&|]*" \
    || true # grep -o exits 1 when nothing matches; an empty result is valid
}

# decide <ask|deny> <reason>. "ask" leaves the decision to the user.
decide() {
  jq -n --arg decision "$1" --arg reason "$2" \
    '{hookSpecificOutput:{hookEventName:"PreToolUse",permissionDecision:$decision,permissionDecisionReason:$reason}}'
  exit 0
}
