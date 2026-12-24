#!/usr/bin/env bash
# shellcheck shell=bash
# Regression tests for the hooks, driven by synthetic payloads.
# Usage: hooks/test.sh [hooks_dir]
# hooks_dir defaults to this script's directory; pass ~/.claude/hooks to test
# the installed copies.

set -euo pipefail

dir="$(cd "${1:-$(dirname "${BASH_SOURCE[0]}")}" && pwd)"
passed=0
failed=0

# check <guard> <allow|ask|deny> <command>
check() {
  local out got
  out="$(jq -n --arg c "$3" '{tool_input:{command:$c}}' | "$dir/$1")"
  got="$(jq -r '.hookSpecificOutput.permissionDecision' <<<"${out:-"{}"}")"
  [ "$got" = null ] && got=allow
  expect "$1: ${3//$'\n'/\\n}" "$2" "$got"
}

# expect <label> <want> <got>
expect() {
  if [ "$2" = "$3" ]; then
    passed=$((passed + 1))
  else
    failed=$((failed + 1))
    printf 'FAIL %s: want %s, got %s\n' "$1" "$2" "$3"
  fi
}

# redacted <text> <want>
redacted() {
  local out
  out="$(jq -n --arg s "$1" '{tool_response:{stdout:$s,stderr:""}}' | "$dir/redact-secrets.sh")"
  expect "redact-secrets.sh: ${2}" "$2" \
    "$(jq -r '.hookSpecificOutput.updatedToolOutput.stdout' <<<"${out:-"{}"}")"
}

c=commit-guard.sh
m=mutation-guard.sh

# commit-guard: allowed
check $c allow 'git status'
check $c allow 'git commit -m "feat: add x"'
check $c allow "git commit -m 'fix(hooks): handle y'"
check $c allow 'git commit -m "feat: handle -n flag"'
check $c allow 'git commit -m "feat: add x" && git log -n 1'
check $c allow $'git commit -m "$(cat <<\'EOF\'\nfeat: add x\n\nBody line.\nEOF\n)"'
check $c allow $'cat > f.sh <<\'EOF\'\necho hi\nEOF\ngit commit -m "feat: add x"'

# commit-guard: denied
check $c ask 'git commit --no-verify -m "feat: add x"'
check $c ask 'git commit -n -m "feat: add x"'
check $c ask 'git commit -m "feat: add x" --no-verify'
check $c deny 'git commit -m "add x"'
check $c deny 'git commit -m "feat: this subject is far longer than the fifty character limit"'
check $c deny 'git commit -m "feat: add x."'
check $c deny $'git commit -m "feat: add x\n\nCo-Authored-By: A <a@b.c>"'
check $c deny $'git commit -m "feat: add x\n\nSigned-off-by: A <a@b.c>"'
check $c deny $'git commit -m "$(cat <<\'EOF\'\nadd x\nEOF\n)"'

check $c deny 'git commit -am "add x"'
check $c deny 'git commit -m"add x"'
check $c deny 'git commit --message="add x"'
check $c deny 'git commit --message "add x"'
check $c deny $'git commit -m \'add x\' -m "feat: body"'
check $c deny 'git -C dir commit -m "add x"'
check $c deny 'rtk git commit -m "add x"'
check $c deny 'git commit -s -m "feat: add x"'
check $c deny 'git commit --signoff -m "feat: add x"'
check $c deny $'git commit -am "feat: add x\n\nCo-Authored-By: A <a@b.c>"'
check $c deny $'git commit -F - <<MSG\nadd x\nMSG'
check $c deny $'git commit -F - <<MSG\nfeat: add x\n\nCo-Authored-By: A <a@b.c>\nMSG'

# commit-guard: needs confirmation
check $c ask 'ALLOW_MUTATION=1 git commit --no-verify -m "feat: add x"'
check $c ask 'git commit -nm "feat: add x"'

# commit-guard: allowed forms
check $c allow 'git commit -am "feat: add x"'
check $c allow 'git commit -uno -m "feat: add x"'
check $c allow $'git commit -m "feat: add x\n\nA body long enough to push the whole message past fifty characters."'
check $c allow 'git log --grep commit -n 3'
check $c allow $'git commit -m "feat: add x" && cat <<EOF\nhello\nEOF'

# mutation-guard: allowed
check $m allow 'git push origin main'
check $m allow 'echo "git push --force"'
check $m allow 'git status && echo "do not git push --force"'
check $m allow 'git push origin main && git log -f'
check $m allow 'kubectl get pods'
check $m allow 'kubectl apply --dry-run=server -f x.yaml'
check $m allow 'kubectl apply --dry-run=client -f x.yaml'
check $m allow 'aws ec2 describe-instances'
check $m allow 'aws s3 ls && echo "aws ec2 terminate-instances"'
check $m ask 'ALLOW_MUTATION=1 aws ec2 terminate-instances --instance-ids i-1 && aws ec2 describe-instances'
check $m allow 'terraform validate'
check $m allow 'terraform plan && echo "terraform apply"'
check $m ask 'ALLOW_MUTATION=1 terraform apply && terraform plan'
check $m allow 'gh pr view 1'
check $m allow 'gh api repos/o/r'
check $m allow 'gh pr view 1 && echo "gh pr create"'
check $m ask 'ALLOW_MUTATION=1 gh pr edit 1 --body-file b.md && gh pr view 1'
check $m allow 'terraform plan'
check $m allow 'helm template . | kubeconform -'
check $m ask 'ALLOW_MUTATION=1 git push --force origin main'
check $m ask 'ALLOW_MUTATION=1 kubectl apply -f x.yaml'

# mutation-guard: needs confirmation
check $m ask 'git push --force origin main'
check $m ask 'git push -f origin main'
check $m ask 'git push --force-with-lease'
check $m ask 'git push origin +main'
check $m ask 'git status && git push -f'
check $m ask 'kubectl apply -f x.yaml'
check $m ask 'kubectl apply --dry-run=none -f x.yaml'
check $m ask 'kubectl delete pod x'
check $m ask 'kubectl get pods && kubectl delete pod x'
check $m ask 'kubectl delete pod x --dry-run=client && kubectl delete pod y'
check $m ask 'aws ec2 terminate-instances --instance-ids i-1'
check $m ask 'gh pr create --title x'
check $m ask 'gh pr edit 1 --title x'
check $m ask 'gh pr merge 1'
check $m ask 'gh api repos/o/r/issues -X POST -f title=x'
check $m ask 'gh api repos/o/r -X DELETE'
check $m ask 'gh pr view 1 && gh pr create --title x'
check $m ask 'aws ec2 describe-instances && aws ec2 terminate-instances --instance-ids i-1'
check $m ask 'terraform apply'
check $m ask 'terraform destroy'
check $m ask 'terraform state rm aws_x.y'
check $m ask 'terraform plan && terraform apply'

# mutation-guard: wrappers and global flags
check $m ask 'rtk git push --force'
check $m ask 'rtk bypass git push -f'
check $m ask 'FOO=1 git push -f'
check $m ask 'git -C dir push -f'
check $m ask 'git push -fu origin x'
check $m ask $'echo "don\'t" && git push -f && echo \'x\''
check $m ask 'for p in a b; do kubectl delete pod x; done'
check $m ask $'aws ec2 \\\n  terminate-instances --instance-ids i-1'
check $m ask 'aws --profile prod ec2 terminate-instances --instance-ids i-1'
check $m ask 'aws --no-cli-pager ec2 terminate-instances --instance-ids i-1'
check $m ask 'kubectl -n prod delete pod x'
check $m ask 'kubectl --context=prod apply -f x.yaml'
check $m ask 'terraform -chdir=infra apply'
check $m ask 'gh pr -R o/r merge 1'

# mutation-guard: further write verbs
check $m ask 'aws s3 rm s3://b --recursive'
check $m ask 'aws s3 rb s3://b'
check $m ask 'aws s3 cp f s3://b/f'
check $m ask 'aws ec2 run-instances --image-id x'
check $m ask 'aws lambda invoke --function-name x out'
check $m ask 'helm upgrade x y'
check $m ask 'helm -n prod uninstall x'
check $m ask 'gh api --method DELETE repos/o/r'
check $m ask 'gh api -XPOST repos/o/r/issues'
check $m ask 'gh api repos/o/r/issues -f title=x'
check $m ask 'gh api -f title=x repos/o/r/issues'
check $m ask 'gh workflow disable x'
check $m ask "gh api graphql -f query='mutation { x }'"

# mutation-guard: reads that look close to writes
check $m allow 'aws --profile prod ec2 describe-instances'
check $m allow 'aws s3 cp s3://b/f .'
check $m allow 'kubectl -n prod get pods'
check $m allow 'kubectl -n prod apply --dry-run=server -f x.yaml'
check $m allow 'helm upgrade x y --dry-run'
check $m allow 'git -C dir push origin main'
check $m allow 'terraform -chdir=infra plan'
check $m allow 'gh api -X GET search/issues -f q=x'
check $m allow "gh api graphql -f query='query { viewer { login } }'"

# redact-secrets. Fakes are assembled at run time so no scanner flags this file.
fake="$(printf 'A%.0s' {1..40})"
redacted "ghp_$fake" '[redacted-github-token]'
redacted "sk-ant-api03-$fake" '[redacted-anthropic-key]'
redacted "sk-$fake" '[redacted-openai-key]'
redacted "sk-proj-ab_c-$fake" '[redacted-openai-key]'
redacted "AKIA${fake:0:16}" '[redacted-aws-access-key]'
redacted "ASIA${fake:0:16}" '[redacted-aws-access-key]'
redacted "glpat-$fake" '[redacted-gitlab-token]'
redacted "xoxb-$fake" '[redacted-slack-token]'
redacted "-----BEGIN RSA PRIVATE KEY-----"$'\n'"$fake"$'\n'"-----END RSA PRIVATE KEY-----" '[redacted-private-key]'
redacted 'plain output' null

# session-context
repo="$(mktemp -d)"
trap 'rm -rf "$repo"' EXIT
git -C "$repo" init -q -b topic
git -C "$repo" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q --allow-empty -m x
branch_line() { (cd "$repo" && "$dir/session-context.sh") | jq -r '.hookSpecificOutput.additionalContext' | sed -n 1p; }
expect 'session-context.sh: branch' 'Git branch: topic' "$(branch_line)"
git -C "$repo" checkout -q --detach
expect 'session-context.sh: detached' 'Git branch: detached HEAD' "$(branch_line)"

printf '%d passed, %d failed (%s)\n' "$passed" "$failed" "$dir"
[ "$failed" -eq 0 ]
