# ai-md-stack

Base, standard configuration I run with Claude Code: a single canonical `AGENTS.md` shared with OpenCode and AbacusAI CLI, plus a small enforcement layer of Claude Code hooks.

Full writeup: [My AI setup: Claude, Abacus, and OpenCode](https://esli.blog/posts/ai-setup-claude-opencode/).

## Tools this targets

- **Claude Code**
- **OpenCode**
- **AbacusAI CLI**

## Layout

```
ai-md-stack/
├── AGENTS.md                        canonical instruction file
├── CLAUDE.md -> AGENTS.md           symlink, same content
├── settings.example.json            hook registration for Claude Code
├── .github/workflows/hooks.yml      lints and tests the hooks
└── hooks/                           Claude Code enforcement layer
    ├── _common.sh
    ├── mutation-guard.sh
    ├── commit-guard.sh
    ├── session-context.sh
    ├── redact-secrets.sh
    └── test.sh
```

## AGENTS.md / CLAUDE.md

OpenCode and AbacusAI CLI read `AGENTS.md` directly. Claude Code reads a project `AGENTS.md` natively since v2.1.277, when the project has no `CLAUDE.md`, but has no user-level equivalent: globally, `~/.claude/CLAUDE.md` has to import it (see [Usage](#usage)). The `CLAUDE.md` symlink in this repository is no longer required at project scope, and it's harmless: Claude Code reads the content once.

This part is shared: AbacusAI CLI only loads `AGENTS.md` from the project workspace, not from a user-level global path, so its copy has to live in each project root rather than symlinked from a single global location.

In a project that needs its own `AGENTS.md` only for AbacusAI CLI, symlink it to the global file and keep the link out of version control. A copy drifts, and can put the same rules in Claude Code's context twice. The global file is itself a symlink to this repository, so here the rules load once.

The file itself is based on the structure from [andrej-karpathy-skills](https://github.com/multica-ai/andrej-karpathy-skills/tree/main), evolved further through running Claude Code across several different environments.

OpenCode loads the global `~/.config/opencode/AGENTS.md` together with the project's `AGENTS.md`, so a project with its own file keeps the global rules without extra configuration.

## hooks/

`AGENTS.md`/`CLAUDE.md` is context, not applied configuration: the model tries to follow it, but nothing guarantees it remembers a rule in a long session. This is the enforcement layer for the rules that must hold regardless.

Claude Code only. Doesn't port to OpenCode's plugin system (`tool.execute.before`/`after`) or to AbacusAI CLI, which has no documented hook mechanism.

- `_common.sh`: the shared `invocation()` helper. It matches a command only in command position and blanks quoted strings, so a guard fires on `terraform plan` but not on `jq --arg c 'terraform plan'`, and a flag check stays inside its own command: `git commit ... && git log -n 1` is not read as `commit -n`. Prefixes such as `sudo`, `rtk` and `VAR=value`, and global flags such as `kubectl -n prod`, do not hide a command.
- `mutation-guard.sh` (`PreToolUse`): asks you to confirm write verbs on `aws`/`gh`/`kubectl`/`helm`/`terraform` and `git push` force variants. `--dry-run` passes for `kubectl` and `helm`. The agent cannot approve its own command. To turn the guard off for a whole session, start it with `ALLOW_MUTATION=1 claude`.
- `commit-guard.sh` (`PreToolUse`): denies `git commit` when the subject breaks the Conventional Commits rules in `AGENTS.md` or the message has attribution trailers, and asks before `--no-verify`.
- `test.sh`: runs synthetic payloads through every hook. `hooks/test.sh ~/.claude/hooks` tests the installed copies.
- `session-context.sh` (`SessionStart`): injects current branch, dirty file count, and last commit into context.
- `redact-secrets.sh` (`PostToolUse`): redacts leaked secrets (GitHub/GitLab/Slack/OpenAI/Anthropic tokens, AWS access keys, PEM blocks) from command output, strips known noise, and truncates large output, via `updatedToolOutput`.

The guards ask instead of denying, so a `claude -p` run, where nobody can answer, has these commands denied.

They read the command text and catch the common slips, not a determined bypass: `bash -c "..."`, `$(...)` inside double quotes, aliases, scripts and tools not listed above are not seen.

CI runs shellcheck, `bash -n` and `hooks/test.sh` on every pull request.

## RTK

Also running [RTK](https://www.rtk-ai.app/) (Rust Token Killer), a CLI proxy that rewrites shell commands before execution to cut token usage. Registered as its own `PreToolUse` hook, separate from the ones in `hooks/`.

```bash
curl -fsSL https://raw.githubusercontent.com/rtk-ai/rtk/master/install.sh | sh
rtk init -g --opencode
```

`rtk init -g` registers the hook and writes `~/.claude/RTK.md`. The `@RTK.md` import lives in `~/.claude/CLAUDE.md`, not in `AGENTS.md`, because the file only exists there. `--opencode` also installs the OpenCode plugin (`~/.config/opencode/plugins/rtk.ts`). Those files are generated, so they are not versioned here.

## ai-memory

[ai-memory](https://github.com/akitaonrails/ai-memory) gives the agents long-term memory: lifecycle hooks, an MCP server and skills. On this host it is wired into Claude Code, OpenCode and AbacusAI CLI. Its hooks carry machine-specific paths and a local port, so `settings.example.json` does not include them.

```bash
curl -fsSL https://github.com/akitaonrails/ai-memory/releases/latest/download/install.sh | sh
ai-memory setup
ai-memory setup --agent opencode2
```

`setup` shows its plan and asks before applying, and re-running changes nothing. OpenCode 2 is only wired when named with `--agent`. It writes `~/.config/opencode/plugins/ai-memory-opencode2.ts`, which is generated and not versioned.

Both installers pipe a remote script to `sh`: read the script before running it.

## Usage

From the root of this repository, on a machine without these files (move existing ones away first):

```bash
mkdir -p ~/.agents ~/.claude ~/.config/opencode
ln -s "$PWD/AGENTS.md" ~/.agents/AGENTS.md
ln -s ~/.agents/AGENTS.md ~/.config/opencode/AGENTS.md
printf '@~/.agents/AGENTS.md\n@RTK.md\n' > ~/.claude/CLAUDE.md

ln -s "$PWD/hooks" ~/.claude/hooks
```

Drop the `@RTK.md` line if you don't use RTK. Then merge the `hooks` block from `settings.example.json` into `~/.claude/settings.json`, and check with `~/.claude/hooks/test.sh`.

Everything is linked, so an edit or a branch switch in this repository changes the live rules and hooks at once.

## Skills

All three tools accept the same skill format, a directory named after the skill containing a `SKILL.md` with `name`/`description` frontmatter. They differ in where they look:

- **Claude Code**: only `~/.claude/skills/`
- **OpenCode**: `~/.config/opencode/skills/`, `~/.claude/skills/`, and `~/.agents/skills/`
- **AbacusAI**: `~/.abacusai/skills/` and `~/.agents/skills/`

`~/.agents/skills/` is read by every tool except Claude Code, and it's where the [`skills`](https://github.com/vercel-labs/skills) CLI installs, so it's the canonical folder. Third-party skills go in with `npx skills add <repo>`, which is what makes one install available to OpenCode and the other tools as well as Claude Code: it writes to `~/.agents/skills/` and, with `claude-code` among the selected agents, creates the `~/.claude/skills/` symlink too. Only a skill you link by hand needs the second link yourself. A skill versioned in its own repository, such as `humanize-br` ([github.com/Esl1h/humanize-br](https://github.com/Esl1h/humanize-br)), gets two links:

```bash
ln -s ~/GIT/humanize-br ~/.agents/skills/humanize-br
ln -s ../../.agents/skills/humanize-br ~/.claude/skills/humanize-br
```

Don't also keep a copy in `~/.config/opencode/skills/`: OpenCode reads all three folders, and with duplicate names only the first one found loads. The frontmatter `name` must match the directory name.

AbacusAI has no user-global instructions file, but it does read user-global skills, so skills are the reliable way to carry personal behavior into AbacusAI sessions.

### Skills in use

Skills are discovered by their `description`, so `AGENTS.md` does not list them. Add a line there only when a skill must be forced for a specific case (e.g. "Before writing pt-BR prose, use the humanize-br skill"). This list exists so the stack can be rebuilt on a new machine:

- `humanize-br`: [github.com/Esl1h/humanize-br](https://github.com/Esl1h/humanize-br), symlinked as shown above.
- `humanize-ai-slop`: [github.com/Esl1h/humanize-ai-slop](https://github.com/Esl1h/humanize-ai-slop), symlinked the same way.
- `hallmark`: [github.com/Nutlope/hallmark](https://github.com/Nutlope/hallmark), `npx skills add Nutlope/hallmark`.
- `find-skills`: [github.com/vercel-labs/skills](https://github.com/vercel-labs/skills), `npx skills add vercel-labs/skills`.
- `diagram-design`: [github.com/cathrynlavery/diagram-design](https://github.com/cathrynlavery/diagram-design), `npx skills add cathrynlavery/diagram-design`.
- `cf-cli`: the skill for Cloudflare's [`cf` CLI](https://github.com/cloudflare/cf), which installs with `npm i -g cf`. The npm package does not ship the skill, and its source repo is not recorded, so install the CLI and copy the skill folder from an existing host.
- `v-repo-audit`: my own, a single `SKILL.md` kept locally and not versioned. Copy `~/.agents/skills/v-repo-audit/` from an existing host and link it like the `humanize-*` skills.
- `ponytail`: a plugin for Claude Code and OpenCode, not a skill folder. Source: [github.com/DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail). Claude Code: `/plugin marketplace add DietrichGebert/ponytail`, then `/plugin install ponytail@ponytail`. OpenCode 2: add `@dietrichgebert/ponytail` to the `plugins` array of `~/.config/opencode/opencode.json`.
- `rust-analyzer-lsp`: a Claude Code LSP plugin, not a skill. `/plugin install rust-analyzer-lsp@claude-plugins-official`.
