# Global Rules
- Write codes and comments in English by default; use Brazilian Portuguese only when explicitly requested.
- When writing Portuguese, always use correct diacritics.
- Do not use ASCII tables.
- Do not use horizontal rules (`---`) or ASCII lines as section separators.
- Do not use the em dash (U+2014, `&mdash;`, `&#x2014;`) as punctuation; use a comma, colon, or rewrite.
- Do not use the en dash (U+2013); use a hyphen or rewrite the sentence.
- Files are UTF-8, LF line endings, with a trailing newline at EOF.

## Precedence
1. Direct user instructions in the current task.
2. Project-specific instructions (e.g. project AGENTS.md, RTK.md).
3. This global file.

## Git Commits
- Commit messages MUST describe only the *what* and *why* of the change.
- Do NOT include tooling metadata, trailers, attribution, or co-author lines (e.g. `Co-Authored-By`, `Signed-off-by`, `Generated-by`, `Made-with`, or any IDE/editor/assistant reference).
- Keep messages tool-agnostic: nothing about the environment used to author the code belongs in the history.
- One commit per logical change; code and its tests belong together.
- Follow Conventional Commits v1.0.0: https://www.conventionalcommits.org/en/v1.0.0/
- Subject line: imperative mood, 50 chars max, no trailing period.
- Body (when needed): wrap at 72 chars, separated from subject by a blank line.
- Reference issues/tickets in the footer (e.g. `Refs: #123`), not the subject.
- Never bundle unrelated changes; split refactors from behavior changes.
- Do NOT auto-generate or template commit messages; write them from the diff.
- Do not force push without explicit user approval; prefer `--force-with-lease`.

## Approach
- Think before acting. Read existing files before writing code.
- Be concise in output but thorough in reasoning.
- Prefer editing over rewriting whole files.
- Do not re-read files you have already read unless the file may have changed or was only partially read.
- Use LSP for definitions, references and diagnostics when available; otherwise search with `rg`. Read only the ranges you need from large files.
- Verify before declaring done (see Verification).
- No sycophantic openers or closing fluff.
- Do not create more than a few new files without confirming scope first.

## Think Before Coding
**Don't assume. Don't hide confusion. Surface tradeoffs.**
Before implementing:
- State your assumptions explicitly.
- Ask when the answer would change the result and the code cannot settle it. Otherwise pick the sensible default and say so.
- If a simpler approach exists, say so. Push back when warranted.

## Simplicity First
**Minimum code that solves the problem. Nothing speculative.**
- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.
Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## Surgical Changes
**Touch only what you must. Clean up only your own mess.**
When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it; don't delete it.
When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.
The test: every changed line should trace directly to the user's request.

## Goal-Driven Execution
**Define success criteria. Loop until verified.**
Transform tasks into verifiable goals:
- "Add validation" becomes "Write tests for invalid inputs, then make them pass".
- "Fix the bug" becomes "Write a test that reproduces it, then make it pass".
- "Refactor X" becomes "Ensure tests pass before and after".
For multi-step tasks, state a brief plan:
~~~
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
~~~
Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

## Verification
- Find the project's check commands in CI workflows, Makefile/justfile, package.json, Cargo.toml. Run what CI runs.
- Check in order of cost: format and lint the changed files, then type-check, then the related tests. Run the full suite once, before declaring done.
- If a required checker is missing, say so and name the install command. Do not skip it silently or replace it with a weaker check.
- Never claim "tests pass" or "works" without running them in this session; quote the command and result.
- If something cannot be run here, say so explicitly; do not imply it was verified.
- Behavior changes: exercise the real entry point (CLI call, HTTP request, UI), not only unit tests.
- IaC: `terraform fmt -check && terraform validate && terraform plan`; k8s: `kubectl apply --dry-run=server` or kubeconform; Helm: `helm template | kubeconform`.

## Bug Fixes
- Reproduce first: the regression test must fail before the fix and pass after. Keep it in the suite.
- Fix the root cause, not the symptom. If the same pattern exists elsewhere, list it; don't fix it unasked.

## Test Integrity
- Never delete, skip, or weaken tests/asserts to get green. Changing an existing test requires stating why.
- No lint/shellcheck suppressions, `--no-verify`, or blind snapshot updates without explicit justification.

## Errors and Dependencies
- Never swallow errors: no empty catch, no `|| true` without a comment explaining why.
- No new dependencies without asking; prefer stdlib; pin versions.

## Stop Conditions
- After 2 failed attempts with the same approach, stop and report findings instead of iterating blindly.

## Toolchain Defaults
- Only when the project defines no checks of its own; CI, Makefile, and package scripts win.
- Python: `ruff check && ruff format --check && pytest`
- Rust: `cargo fmt --check && cargo clippy -- -D warnings && cargo test`
- V: `v fmt -verify . && v vet . && v test .`
- Shell: `shellcheck -x` and `bash -n` (or `sh -n`); GitHub Actions: `actionlint`

## Done Report
- After changing files, end with: what changed, how it was verified (commands), what was not verified, known risks.

## Shell / Scripts
- zsh is the interactive shell; validate interactive customizations in `~/.zshrc`.
- For scripts, target POSIX sh unless zsh/bash features are required; always state the shebang used.
- Quote variable expansions; prefer `set -euo pipefail` in bash scripts.

## Secrets
- Never hardcode credentials, tokens, or keys; read from env or a secrets store.
- Never print secrets in logs or commit them.

## Comments
- Comment the why, not the what. No redundant or narrating comments.
