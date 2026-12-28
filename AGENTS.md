# AI Agent Guidelines

Personal macOS dotfiles: Zsh, Neovim, tmux, Ghostty, Git, and AI coding tool profiles. [README.md](README.md) is the source of truth for installation and behavior. This file adds what agents need to work safely here. The global policy ([global/AGENTS.md](global/AGENTS.md)) still applies; this file only tightens it.

## Invariants

Every change keeps these true:

1. **`main` always works.** Every machine runs the `main` worktree unless another checkout is selected.
2. **Install steps are idempotent.** Running a step again changes nothing that is already correct.
3. **The repository is machine-agnostic.** It installs unchanged on every machine.
4. **No secrets on disk.** Keys and credentials live only in a password manager.

## Terms

- **Checkout**: a worktree of the bare repository at `~/Developer/dotfiles` (`.bare` plus a `.git` file pointing at it). `~/Developer/dotfiles/main` is the production checkout; feature worktrees sit beside it.
- **Selected checkout**: the checkout the installed links point at, `main` by default.
- **Live configuration**: the installed links (`~/.zshrc`, `~/.config/*`, `~/.git-templates`, agent instruction files, and others) that point into the selected checkout.
- **Machine-local**: untracked files that hold one machine's settings (see Machine-agnostic dotfiles).

## Layout

```text
bin/          Scripts on PATH
config/       One directory per app, each linked to ~/.config/<name>
git/          gitconfig, hook dispatchers (templates/hooks/) and hooks (hooks/)
zsh/          zshrc, zshenv, aliases, functions (functions/, functions.zsh, git.zsh)
install/      One script per install.sh step, plus lib.zsh and brewfile
global/       AGENTS.md: the global agent policy every agent tool links to
claude/       Claude Code profiles (see claude/PROFILES.md)
codex/        Codex profiles (see codex/PROFILES.md)
copilot/      Copilot CLI instructions and hooks
pi/           Pi agent extensions and settings merged by install/link.zsh
antigravity/  Antigravity settings and merge filter, used by install/link.zsh and bin/shims/agy
opencode/     OpenCode config linked to ~/.config/opencode/opencode.json
docs/         Integration guides
evals/        Recurring agent failures replayed through the Claude Code CLI
```

## Hard rules

### Three ways to hurt the live machine

1. **Selecting a checkout.** `./install.sh use` (or `bin/dotfiles-use`) points the installed links at another worktree, which changes every terminal and application at once. Ask before running it, and switch back afterward with `dotfiles-use` from `~/Developer/dotfiles/main`. Never switch branches inside the `main` worktree.
2. **Running `./install.sh`.** Every subcommand (`all`, `tools`, `link`, `theme apply`, and others) changes the live machine. Run it only when asked. To rehearse linking, use a throwaway home: `HOME=$(mktemp -d) zsh install/link.zsh`. It clones repositories, builds the plan CLI, and sets up the agent profiles in that home.
3. **Writing through installed links.** An edit through `~/.config` or another link lands in the selected checkout, `main` by default. Edit files in your feature worktree only. Tools that write through the links, such as `Lazy sync` updating `lazy-lock.json` or `install.sh theme apply`, change the selected checkout too.

### Branches

The global branch rules apply. Never edit or commit in the `main` worktree.

- Reuse the current feature branch and worktree unless the user explicitly requests a new branch. When starting from `main` or a detached HEAD, create a feature worktree with `wt switch -c <branch>`, based on `origin/main`. Use another base only when the user asks.
- Remove worktrees with `wt remove` or `wt merge`. Their `pre-remove` hook (`.config/wt.toml`) points the machine back at `main` when the worktree being removed is selected. After removing one any other way, run `~/Developer/dotfiles/main/bin/dotfiles-use ~/Developer/dotfiles/main`.
- Run every command from the worktree root with repo-relative paths. Paths under `~/Developer/dotfiles/main` validate `main`, not your changes.

### Machine-agnostic dotfiles

- Never put machine names, hostnames, local usernames, or absolute home paths (`/Users/<name>`) in tracked files or commit messages. Use `$HOME` or `~`.
- Never edit tracked config to fix a problem on one machine. Find the machine-local cause.
- Machine-specific settings belong in untracked files: `~/.gitconfig-local` or `~/.config/git/config` for Git, `git config --local` for one repository, `~/.localrc` for Zsh, and `~/.ssh/config` (machine-owned) for SSH.
- Each machine signs in to exactly one GitHub account. Code that needs it reads `git config github.user`; never hardcode GitHub account or organization names. Extra personal organizations are `github.org` values in `~/.gitconfig-local`.
- Before committing, search the diff for hostnames, usernames, and `/Users/` paths.

### Security

- Never commit, log, or expose secrets, API keys, or credentials. CI runs a betterleaks scan; local secret-scan hooks are set up per machine and per repository, not by these dotfiles.
- Never write SSH key files to disk, including public keys for `IdentityFile` pinning. The password manager's SSH agent serves every key, including the Git signing key set in `~/.gitconfig-local`. Fix key selection there, not with files in `~/.ssh`.
- GitHub remotes use SSH with Git's defaults. Do not add URL rewrites (`insteadOf`, `pushInsteadOf`) or credential helpers to the tracked gitconfig; machine-specific transport settings belong in untracked config.
- Zsh runs `compinit -C`, which skips the check for insecure completion directories. Add completion paths only from directories the user owns.

### Boundaries

- Never modify the Claude Code status line: the `statusLine` block in `claude/settings.base.json`, `claude/statusline-command.sh`, or the generated `settings.json` in any Claude profile. The user manages it.
- Do not add skills here. Personal skills live in the [skills repository](https://github.com/hacker1db/skills), cloned to `$HOME/Developer/skills` and managed by `skillctl`; read its README before changing skill behavior.
- Keep shared agent policy in `global/AGENTS.md`, and edit it only when asked. The per-tool instruction files link to it; [README.md](README.md#ai-tools-and-shared-instructions) lists them. `claude/CLAUDE.md` contains only `@AGENTS.md`.
- Plan-manager integration is described in [docs/plan-manager.md](docs/plan-manager.md).

## Defaults

### Validation

Run the checks in [README.md](README.md#validation) from the repository root. In addition:

- `zsh install/agent-profiles.zsh --check` is a read-only audit of the installed Claude and Codex profiles.
- Neovim has no automated tests. Check it interactively with `nvim +checkhealth`.
- Report a startup timing only after measuring it with `time zsh -i -c exit`.

### Checklist: changing an install or link step

Install and link steps break most often when they rely on the author's own shell. Before finishing such a change, say which of these applied. The checklist covers surfaces the change already touches; it does not widen scope.

- [ ] `zsh -n` passes on every changed script.
- [ ] A rehearsal in a throwaway home succeeds, and a second run changes nothing.
- [ ] The step works in a non-interactive shell, without interactive Zsh settings or a PATH from your terminal.
- [ ] Existing paths that are not links are replaced only when identical to the source, otherwise left in place with a warning; never backed up or overwritten.
- [ ] README describes any changed installed file or behavior.
- [ ] `install/agent-profiles.zsh --check` covers any changed profile link.

### General

- Do not add new scripts. Extend or refactor the existing ones (`install/*.zsh`, `install/lib.zsh`, `bin/`, `zsh/`), and share helpers through `install/lib.zsh`.
- Do not add tests or test files. Validation is the syntax and lint checks above. The exception is `evals/`: add a case there when an agent failure keeps recurring.
- Do not add code comments unless asked.
- Check for existing functionality before adding more, and check `install/brewfile` and `install/tools.zsh` before assuming a tool is installed.
- Indentation follows `.editorconfig`.

### Zsh

- Run shell commands with `/bin/zsh`, not Bash. Check syntax with `zsh -n`, never `bash -n`. Label shell code blocks `zsh`.
- Use `[[ ]]` for tests.
- Define functions in `zsh/functions/` (autoloaded, one per file) or `zsh/functions.zsh`.
- Guard external commands, completions, and evals with an existence check:

  ```zsh
  if command -v kubectl &> /dev/null; then
      source <(kubectl completion zsh)
  fi
  ```

### Neovim

- lazy.nvim imports `lua/plugins/` and its `extra`, `git`, `ui`, `lsp`, and `mini` subdirectories. Add one spec file per plugin in the matching subdirectory, returning a lazy.nvim spec table.
- Leader and local leader are both `;`. Keymaps live in `lua/core/keymaps.lua` or the plugin's `keys`. Grep for a mapping before adding one.
- Use double-quoted strings.
- Use blink.cmp, not nvim-cmp. Use the Snacks explorer, not nvim-tree. Use the Snacks picker for files, buffers, grep, and help, and keep the existing Telescope Git pickers.
- Prefer mini.nvim modules, and record new ones in `lua/plugins/mini/mini.md`.
- LSP servers are configured in `lua/plugins/lsp/lspconfig.lua`, formatting in conform.nvim, and linting in nvim-lint.

### Config directories

New app config goes in `config/<app>/`. `install.sh link` links it to `~/.config/<app>`, and skips any existing path that is not a symlink. Move or back up existing configuration at that path before linking.

### Commits

- Format: `type(scope): description`.
- Types: feat, fix, perf, refactor, docs, style, test, chore.
- Scopes name the area: install, zsh, nvim, tmux, git, ssh, ghostty, claude, codex, agents.
