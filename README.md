# Dotfiles

Personal macOS development configuration for Zsh, Neovim, tmux, Ghostty, Git, and AI coding tools. Installation is split into scripts under `install/`; application settings live under `config/`.

![Neovim, file tree, and Git log in tmux](docs/screenshot.png)

To regenerate the screenshot, see [Screenshots](docs/screenshots.md).

## Installation

On a new machine, run:

```zsh
zsh -c "$(curl -fsSL https://raw.githubusercontent.com/hacker1db/Dotfiles/main/install.sh)"
```

When `install.sh` runs outside a checkout, it clones the repository bare into `~/Developer/dotfiles` with a `main` worktree (the layout `bin/git-bare-clone` creates), then runs `~/Developer/dotfiles/main/install.sh all`. Pass a step to run it instead of `all`: `zsh -c "$(curl ...)" _ link`. On macOS it first checks for the Xcode Command Line Tools, which provide Git, and starts their installer if they are missing; run the command again once they finish. On Linux, `sh -c` or `bash -c` also work: a POSIX prologue installs zsh, Git, curl, and the Homebrew build prerequisites with apt, dnf, pacman, or zypper (through `sudo` unless run as root) when any are missing, then reruns the installer under zsh. Rerunning resumes an interrupted clone and skips steps already done, and it stops if `~/Developer/dotfiles/.bare` or `main` exists but is not this repository. If `~/Developer/dotfiles` is a plain clone of this repository, the bootstrap converts it to the bare layout: with no local changes or unpushed commits, it removes the old checkout (untracked files stay in place) and creates the `main` worktree; otherwise it stops and says what to move aside.

The first clone uses HTTPS because no SSH agent is set up yet; the repository is public, so it needs no credentials. Once SSH works, switch its remote with `git -C ~/Developer/dotfiles remote set-url origin git@github.com:hacker1db/Dotfiles.git`. The installed links always point at `~/Developer/dotfiles/main`, and branch worktrees (`wt switch -c <branch>`) land beside it in `~/Developer/dotfiles/`.

Each step under `install/` is one zsh script with the same name; `install.sh` runs them in order. The scripts change macOS preferences and configure applications, so review them before a full run. Every step resolves `DOTFILES` from the checkout that contains it, so a stale value from an older shell setup is ignored. `link` never makes backup copies. A regular file where a link belongs (for example `~/.zshrc` or `~/.zshenv`) is replaced only when its content matches the dotfiles source; otherwise it is left in place with a warning that names the file and the command to replace it (carry machine-specific settings over to `~/.localrc` first). When run in a terminal, `all` and `link` finish by starting a fresh Zsh with `DOTFILES` cleared, so the current terminal picks up the new configuration.

To try the configuration from a different worktree, select it explicitly:

```zsh
wt switch -c my-change
./install.sh use
```

`use` retargets existing configuration symlinks from the active checkout to the selected checkout, including Zerobit Code's `client-settings.json` and `keybindings.json`, then opens a fresh Zsh automatically when run in a terminal. It preserves unmanaged files, checks replacement paths before changing links, and runs no package installs. Zsh derives `DOTFILES` from its selected configuration file. Other existing terminals need to reload; applications load the selected configuration when they next reload or restart. This selection applies across terminals. Keep the selected worktree until you switch away from it. Noninteractive invocations only update the links.

From the selected feature shell, switch back with:

```zsh
cd ~/Developer/dotfiles/main
dotfiles-use
```

`dotfiles-use [checkout]` accepts a path or the name of a branch checked out in a worktree (`dotfiles-use main`), and defaults to the current directory. `./install.sh use` defaults to the worktree containing that installer. Switching works even after the previously selected worktree was deleted: links into any worktree of the repository, live or removed, move to the selected checkout, and generated agent profiles under `claude/.local` and `codex/.local` are copied over when the selected checkout lacks them. Links with no counterpart in the selected checkout are left alone and listed, so `install.sh link` can repair them.

`wt remove` and `wt merge` run the `pre-remove` hook in `.config/wt.toml`, which switches the machine back to `main` before deleting the selected worktree (approve it the first time wt asks). If a selected worktree disappears another way, for example after merging on another machine, restore the shell with:

```zsh
~/Developer/dotfiles/main/bin/dotfiles-use ~/Developer/dotfiles/main
```

Homebrew 7 asks for confirmation before installing or upgrading packages. `HOMEBREW_NO_ASK=1` turns this off: `install/tools.zsh` sets it for the install, and `zsh/brew.zsh` exports it for interactive shells, so neither stops at `[y/n]` prompts. Bundle applies the trust declarations in `install/brewfile`. Remove the export from `zsh/brew.zsh` to get the prompts back.

| Command | Purpose |
| --- | --- |
| `./install.sh tools` | Install Homebrew, the tools declared in `install/brewfile` (removing undeclared Homebrew and App Store packages), and developer tools; finish with the deferred installs and `chsh` |
| `./install.sh link` | Link configuration into `$HOME`, clone clitools and plan-manager, configure the Git identity and signing key, install the Go `plan` CLI, and generate and link the Claude Code profiles and the Codex Foundry home |
| `./install.sh node` | Install pnpm (standalone installer, if missing) and pnpm global tools; run `readwise login` when interactive |
| `./install.sh dotnet` | Install .NET SDKs, runtimes, and global tools |
| `./install.sh osx` | Apply macOS preferences, create standard folders, and install NvimTmux.app with `duti` associations and its `~/.local/bin/zed` shim |
| `./install.sh browser list` | List browsers that can be the default (`apply <name>`, `current`, and `sync` also work) |
| `./install.sh theme list` | List theme candidates (`apply <name>`, `current`, and `sync` also work) |
| `./install.sh tmux-plugins` | Bootstrap TPM at `~/.local/share/tmux/plugins/tpm` |
| `./install.sh deferred` | Finish the Brewfile installation and cleanup that were skipped because they need a password, then `chsh` |

`all` runs tools, link, node, dotnet, osx, theme, browser, and tmux-plugins, in that order, then the deferred installs and shell change. The link step finishes by generating the agent profiles (`install/agent-profiles.zsh`). Linking runs after the tools so `~/.gitconfig` (GitHub remotes use SSH) and the clitools and plan-manager clones work on the first pass. Steps that ask for your macOS password (casks that need `sudo`, Mac App Store installs, and `chsh`) are moved to the end; see [install password prompts](docs/install-password-prompts.md). Individual steps can be rerun, but package updates, authentication, and generated settings are not no-op operations.

`DOTFILES_NONINTERACTIVE=1 ./install.sh link` suppresses the Git identity and signing-key prompts; it does not suppress every authentication prompt.

The link step enables Vim mode for the personal and Foundry Codex CLI composers, pins `history.persistence = "save-all"` in Foundry, and clears restrictive `history.persistence` or `history.max_bytes` settings in the personal `config.toml`. The linked Zsh environment defaults `VISUAL` to Neovim for the Codex `Ctrl+G` prompt editor and honors an existing `VISUAL`.

### Homebrew tools

`install/brewfile` is the source of truth for Homebrew formulas, casks, taps, and Mac App Store apps. `./install.sh tools` uses Bundle directly:

```zsh
brew bundle install --file=install/brewfile
brew bundle cleanup --file=install/brewfile --brews --cask --tap --mas --force
```

Cleanup runs only after installation succeeds. During `./install.sh all`, the deferred pass finishes Bundle installation before cleanup. Removal is scoped to the same package types captured in the Brewfile; separately installed npm/pnpm globals, Go tools, and native installers are not removed.

`brew-cleanup` keeps its original capture behavior: dump installed packages into the Brewfile, validate the formula list, replace the file, then run `brew cleanup` and `brew doctor`. It records this machine's inventory, so review the diff before committing; declarations for tools absent from this machine may disappear. `brew doctor` warnings can return a failure after capture succeeded.

To retire a tool, remove its Brewfile declaration and run the installer on each machine. Do not run capture first, because it would record the still-installed tool again. To preview removal without accepting prompts, run `brew bundle cleanup --file=install/brewfile --brews --cask --tap --mas < /dev/null`.

### Linux dev container

`.devcontainer/devcontainer.json` targets Podman and Ubuntu 24.04 on the host's native architecture. Open a worktree directory, such as `~/Developer/dotfiles/<branch>`. The parent repository is mounted at its original absolute path so Git can resolve the bare repository and worktree metadata without rewriting host Git links. This mount includes sibling worktrees; container edits are host edits.

Set the VS Code Dev Containers Docker path to `podman`, or use the Dev Containers CLI:

```zsh
devcontainer up --workspace-folder . --docker-path podman
```

The configuration uses Podman's `--userns=keep-id:uid=1000,gid=1000` and disables automatic UID updates to preserve the image's `vscode` user mapping. Docker does not support this flag.

Creation runs `install.sh all` and waits for it to finish before attaching. Each start checks the Linux login shell, Git worktree access, interactive Zsh checkout selection, Neovim startup, and tmux configuration. The tmux check uses a separate server and cleans it up on failure.

Full installation currently requires resolving the Linux gaps in [Linux compatibility](docs/linux-compatibility.md), including macOS-only Brewfile formulae and noninteractive shell setup. A failed installation stops container setup; the smoke check does not make a partial installation successful. Initial installation can be slow when formulae build from source on ARM Linux.

## Shell and terminal workflow

- Zsh loads `zsh/**/*.zsh`, autoloads `zsh/functions/`, and reads `~/.localrc` for local overrides.
- Starship supplies the prompt; zoxide provides `cd`; eza provides `l` and `ll`.
- `r!` and `reload!` source `~/.zshrc` in the current shell. If a Homebrew upgrade removed that shell's module directory, `.zshrc` starts fresh Zsh to restore completion support.
- fzf-tab uses zfetch; completion includes kubectl, 1Password, sesh, and skillctl. fnm selects Node versions when entering directories with Node project markers.
- `zsh/agent-shell`, sourced last, applies only to Claude Code's noninteractive shells (`CLAUDECODE` is set). It makes them behave like Bash where agents expect it: unmatched globs are passed through, unquoted variables split into words, and one-letter aliases are removed so helper functions can use those names. Where `timeout` is missing, as on macOS, it defines a compatible function.
- Startup avoids running external tools: `cached_init` stores the output of `brew shellenv`, starship, zoxide, wt, fnm, and the completion generators in `~/.cache/zsh/init/` and regenerates a file when its tool's binary changes. pyenv initializes on first `pyenv` call, fnm creates its per-shell multishell on first `fnm` call or Node project directory, and nvm is not loaded. Run `rm -rf ~/.cache/zsh/init` to force regeneration.
- Plan completion uses native Zsh output when supported and falls back to Bash completion through the initialized `bashcompinit` for older CLI installations.
- `daily` opens a dated SecondBrain note, `yy` changes directory through Yazi, `ts` and Alt+s select sesh sessions, and `gh-rate-limit` inspects GitHub limits.
- Ghostty uses `config/ghostty/config`: JetBrains Mono italic at 14pt, 87% opacity, blur, the Eldritch theme, and clipboard copy-on-select. The old WezTerm configuration has been removed.
- Rex (terminal multiplexer) uses `config/rex/init.lua`, migrated from the tmux and Ghostty bindings. When tmux is the focused program, Ctrl+a and Ctrl+h/j/k/l pass through to tmux; otherwise Rex handles them with the same keys: Ctrl+a prefix for splits, pane focus (h/j/k/l), resize (H/J/K/L, or Ctrl+a Ctrl+r for a repeat mode), zoom, close, new tab, and config reload, and Ctrl+h/j/k/l move between panes (left to vim, nvim, and fzf, like vim-tmux-navigator). Colors match Ghostty: run "Import Eldritch Theme" from the Rex command palette once to import `config/ghostty/themes/Eldritch`, or "Import Current Theme" after `theme apply` to import the Ghostty theme for `config/theme/current` (for example `Dark-Night`); Rex keeps its own copy and does not follow Ghostty. Popups, copy mode, plugins, and shell-command bindings have no Rex counterpart. Rex keeps its app settings (font, appearance, panes, tabs) in macOS defaults, not `init.lua`; `install.sh osx` writes them to `com.superlogical.rex`.
- Rex tools live in `config/rex/init.lua` as command palette actions (category Git, Agents, Security, Notes, Navigate, Tools). Each also has a key: Cmd+; then a letter. Rex.app never sends a key bound to an init.lua action to the server, and key handlers can't show prompts, so each key runs `rex do <action>` in the background instead. Cmd+; Space lists every tool and its key. Keys: `b` switch or create a branch, `p` open a ~/Developer project in a new tab, `w` open a worktree, `g` pull requests (check out, browser, diff, checks, agent review), `s` stage or unstage files, `d` dev layout (nvim, shell, lazygit), `c` launch an agent in a split, `y` command snippets, `o` kill a listening port, `f` open fleet hosts (pick several to run one command on each), `t` agent tower (every agent pane, the ones that need you first), Shift+t broadcast a prompt to several agents, `i` IOC lens (CVE, GHSA, URL, IP, JWT, SHA-256 on screen), `v` secret sweep before screen sharing, Shift+e save the pane as evidence in `~/.local/share/rex/evidence`, `u` capture screen lines to `$REX_CAPTURE_NOTE` (default `~/.local/share/rex/captures.md`), `e` open a `file:line` from the output in nvim, Shift+p active plans, `n` search the vault and read a note in a floating nvim, `j` peek at any pane, Shift+m mute chimes. Ctrl+a z hides or shows floating panes, Ctrl+a Z opens a new floating pane, and Ctrl+a m enters a move mode (h/j/k/l move the pane, f floats it, t moves it to a new tab, = balances, Esc exits). Run "Rex: Self-Test Tools" (or `rex do rex_selftest`) to check every tool's data source without prompting.
- `config/rex/automation.lua` runs in the background via "Rex: Start Automation" or `rex do ~/.config/rex/automation.lua --all`. It labels panes `repo:branch` or `agent · state · folder`, chimes and notifies when an agent stops working, plays a sound and focuses an agent pane that rings the bell (set `REX_BELL_FOCUS=0` to turn off focusing), and alerts when a pane exits with an error. It never replaces a label you set yourself. Stop it with "Rex: Stop Automation".
- tmux lives in `config/tmux/tmux.conf`, uses Ctrl+a as its prefix, and includes vi copy mode, mouse support, undercurl colors, session persistence through resurrect/continuum, and Neovim pane navigation. Prefix+o opens sesh; prefix+g opens lazygit; prefix+G opens gh-dash; prefix+O opens the fleet dashboard popup; prefix+u uses the fzf URL picker. `tm` lists sessions or creates one (`tm <name>`); inside tmux it switches the current client instead of nesting.
- Automatic window names follow the active pane's directory and show its final two path components (for example, `dotfiles/main`). Prefix+F searches full working-directory paths across tmux panes, including inactive splits, and jumps to the selected pane. Existing manual names can opt back into automatic naming with `tmux set-window-option -u automatic-rename` from the window.
- ai-usage reads `config/ai-usage/projects.yaml`, linked at `~/.config/ai-usage/`, for its ownership rules and dashboard profile filters (`profiles:`). By default GitHub user-owned repos are labeled personal and org-owned repos org; the file holds exceptions.
- `./install.sh tmux-plugins` bootstraps TPM at `~/.local/share/tmux/plugins/tpm`, copying an existing plugin directory from a dotfiles worktree when available and otherwise cloning `git@github.com:tmux-plugins/tpm` (fetched over HTTPS once `~/.gitconfig` is linked). Plugin storage is shared across worktrees. Incomplete installations fail with a diagnostic. Reload tmux, then press Ctrl+a followed by Shift+i to install configured plugins.
- `tmux-reload-all` reloads the server configuration, refreshes attached clients, and starts a fresh Zsh in the current terminal. Run it once in each affected shell after a Homebrew Zsh upgrade; other panes keep their running programs. Reloading configuration alone cannot restore module files removed from an older Zsh installation.

### Zerobit Code (zb)

Dotfiles configure Zerobit Code, the `zerobit` fork of T3 Code, through the lowercase zb commands. Stock T3 Code is not customized: it runs with its own defaults. The link step replaces the settings links that earlier versions put into `~/.t3` with copies of the files they pointed to, so T3 Code keeps its settings without writing into a checkout, and removes the remaining links and drop-in. See [Zerobit Code configuration](docs/zerobit.md).

`bin/zbm` is the zb front end: fzf menus, tmux popups, and shortcuts on top of the `zerobit` CLI. Run `zbm` alone for a menu, or use `zbm threads`, `zbm projects`, `zbm new [project] [message]`, `zbm start [dir]`, `zbm send`, `zbm steer`, `zbm stop`, `zbm watch`, `zbm window`, `zbm show`, `zbm web`, `zbm add`, `zbm rename`, `zbm rm`, `zbm open`, and `zbm worktree [open|add|thread|new]`. Other subcommands, such as `zbm pair`, go straight to `zerobit`. Projects can be named by id, title, or any path inside them. Project and thread lists come from Zerobit's state database, opened read-only, with `zerobit project list` as the fallback. `zsh/functions/_zbm` completes live project ids, thread ids and model slugs. After first install, run `rm ~/.zcompdump-*; exec zsh` so `compinit -C` picks up `_zbm`.

Neovim (`:ZbStart`, `:ZbSend`, `:ZbSteer`, `:ZbStop`, `:ZbShow`, `:ZbThreads`, `:ZbProviders`, under `<leader>T`; Vim requires user commands to start with an uppercase letter) and tmux (`prefix A` menu, `prefix C-t` start, via `bin/zbm`) drive the same threads without the desktop app. Set `ZEROBIT_CLI` to use a different `zerobit` build. See [zb from Neovim and tmux](docs/zb-nvim-tmux.md).

### Worktrunk and Git worktrees

`wt` shell integration is loaded from Zsh. User settings are in [config/worktrunk/config.toml](config/worktrunk/config.toml), linked at `~/.config/worktrunk/config.toml`. Worktrees use sibling directories named after sanitized branches. Commit generation calls the configured `ocr` command, which must be available separately.

```sh
wt switch --create feature/my-change
wt pull-all
```

`wt pull-all` fetches every remote with pruning, then runs `git pull --ff-only --no-autostash` in each worktree **of the current repository** using that branch's configured upstream. Worktrees without a resolvable upstream, including detached worktrees, are skipped. A failed initial fetch stops the operation; individual pull failures are reported while remaining worktrees continue. Diverged branches require manual resolution. Local edits are not stashed; Git refuses updates that would overwrite them. This does not discover unrelated repositories or change remote URLs.

`wt-pull-all` in `zsh/functions.zsh` is the fuller sync. It fetches all remotes with pruning, runs `wt switch --no-cd --no-hooks` for every remote branch of `origin` that has no worktree yet and is not already merged into the default branch, fast-forwards every worktree the same way the alias does, and then confirms the local default branch matches its upstream. When the default branch is not checked out anywhere it is fast-forwarded as a plain ref, so the primary worktree can stay on a feature branch. A default branch that is behind or diverged is reported and makes the command exit non-zero. Finally `wt step prune --foreground` removes worktrees and branches already merged into the default branch, keeping Worktrunk's one-day age guard for fresh worktrees. `wt-pull-all --dry-run` prints the worktrees it would add and previews the prune without changing anything. Reload it with `source ~/Developer/dotfiles/main/zsh/functions.zsh`. `cob` wraps `wt switch --create`. `gcc` invokes `git-clean-merged`, which can delete merged local **and remote** branches.

#### Bare clones

`bin/git-bare-clone` sets up a repository for working only in worktrees, the same layout `install.sh` uses for `~/Developer/dotfiles`:

```text
<name>/
  .bare/      Git data
  .git        gitdir pointer to ./.bare
  main/       first worktree
```

It configures `origin` to fetch every branch and creates the first worktree from the remote's default branch, so `wt switch` works immediately.

```zsh
git-bare-clone git@github.com:user/repo.git           # clone an existing repository
git-bare-clone --init my-project                      # new repository with an empty first commit
git-bare-clone --init my-project --remote <url>       # also add origin
git-bare-clone --init my-project --create --org <org> # also create the GitHub repository with gh and push
git-bare-clone --fix [<path>]                         # repair a missing .git pointer or fetch refspec
```

`--init` without a name converts the current directory, moving its files into the first worktree and committing them. `-l <dir>` changes the `.bare` location and `--branch` the first branch. Run `git-bare-clone --help` for every option.

## Neovim

Configuration: `config/nvim/`. lazy.nvim imports `lua/plugins/` and its `extra`, `git`, `ui`, `lsp`, and `mini` subdirectories.

| Area | Current configuration |
| --- | --- |
| Completion | blink.cmp, LuaSnip, Copilot completion integration |
| LSP | mason.nvim, lspconfig, lspsaga; TypeScript tools, gopls, Lua, Python, Terraform, Docker, YAML, markdown-oxide, and harper-ls |
| Formatting/linting | conform.nvim and nvim-lint |
| Indentation | 4 spaces by default; a project's `.editorconfig` overrides it through Neovim's built-in support (on by default, no plugin). Prettier, StyLua, and shfmt read the same file when formatting on save |
| Navigation/UI | Snacks explorer, picker, dashboard, notifier, indent, terminal, and zen; lualine, noice, which-key, trouble |
| Git | Fugitive, Gitsigns, Neogit, Octo; Telescope Git pickers and Snacks Git views |
| Editing | mini.ai, mini.comment, mini.icons, mini.pairs, mini.surround; Treesitter context, textobjects, and autotag |
| Markdown | Obsidian integration, render-markdown, heading capitalization, filetype-specific folds, `.svx` Markdown detection, and vault-backed LuaSnip templates |
| AI/testing/debugging | Copilot, CopilotChat, vim-test, and DAP configuration |
| Colors | Eldritch and custom diagnostic/heading highlights |

`;` is both the leader and local leader. Use `<leader>e` for the explorer, `<leader>ff` for files, `<leader>fr` for recent files, `<leader>/` for grep, `<leader>,` for buffers, and `<leader>sh` for help. `gd`/`gr` navigate LSP definitions/references. See `lua/core/keymaps.lua` and plugin `keys` tables for the complete mappings; some Git mappings are defined in both places.

The former nvim-cmp and nvim-tree configurations are removed. mini.files, mini.pick, and Avante are not configured. [Mini plugin notes](config/nvim/lua/plugins/mini/mini.md) describe the active modules. mini.bracketed, mini.diff, and undotree are top-level specs in `lua/plugins/` and load like the rest.

```sh
nvim +checkhealth
nvim --headless "+Lazy! sync" +qa
```

Plugin sync installs/updates plugins and can modify `lazy-lock.json`; it is not a read-only check. Obsidian and snippet configuration assumes a personal SecondBrain vault; adjust those paths for another machine.

## Git identities and hooks

Each machine uses one GitHub user. `git/gitconfig.symlink` holds account-neutral defaults: `hunk pager`, Delta for interactive diffs, and fast-forward-only pulls. The machine's `user.name`, `user.email`, `github.user`, `user.signingkey`, and `gpg.ssh.program` live in the untracked `~/.gitconfig-local`, which `~/.gitconfig` includes last. `./install.sh link` prompts for each value and enables commit and tag signing once a signing key is set. Commits are signed with SSH keys from your SSH agent; `~/.ssh/config` is left to each machine.

### Hooks

New repositories can inherit `git/templates/hooks/` through `~/.git-templates`, which `install.sh link` creates and `install.sh use` repoints at the selected checkout. The dispatcher resolves `git/hooks/` from the checkout `~/.gitconfig` links to, falling back to `~/Developer/dotfiles/main`. Git copies template hooks only at clone time, so `install.sh link` also replaces stale dispatcher copies in existing repositories under `~/Developer` (override with colon-separated `DOTFILES_HOOK_ROOTS`). It runs matching files there and propagates failures: JSCS/JSHint pre-commit checks and recent-branch tracking after checkout/merge. These dotfiles install no secret-scan hooks for Git or agents; set those up per machine and per repository.

## CI and security scanning

CI runs syntax checks, Luacheck, a betterleaks secret scan, dependency review, and CodeQL. See [CI and security scanning](docs/ci.md).

## Zerobit Code

When Zerobit Code's data directory exists, installation registers zb providers for Claude personal, work subscription, and Foundry, plus default Codex and a Codex Foundry placeholder. It discovers additional Codex homes and reports missing profile settings as disabled entries. Run `bin/zb-config providers --check` to audit alignment. `client-settings.json` and `keybindings.json` are symlinked from `config/zerobit/`; `settings.json` stays local. The link step also publishes and selects the tracked Dark Night theme when the `zerobit` CLI is available. Lua configuration for Zerobit is coming and will later replace these JSON files. Stock T3 Code is left with its own defaults. Credentials stay local. See [Zerobit Code configuration](docs/zerobit.md) for setup and the stock T3 cleanup.

## AI tools and shared instructions

| Tool | Source | Installed instruction file |
| --- | --- | --- |
| Claude Code | `claude/CLAUDE.md` | `~/.claude-{personal,subscription,foundry}/CLAUDE.md` |
| Codex | `global/AGENTS.md` | `~/.codex/AGENTS.md` |
| Copilot CLI | `global/AGENTS.md` | `~/.copilot/copilot-instructions.md` |
| Antigravity CLI (`agy`) | `global/AGENTS.md` | `~/.gemini/GEMINI.md` and each Zerobit Antigravity provider's `GEMINI.md` |

Edit root `AGENTS.md` for repository guidance and `global/AGENTS.md` for the single shared policy. `claude/CLAUDE.md` contains only `@AGENTS.md`. Its sibling `claude/AGENTS.md` and the other tool instruction sources are symlinks to the shared policy. `./install.sh link` links the Codex, Copilot, and Antigravity files and backs up anything already there, then links each Claude profile's `CLAUDE.md` and `AGENTS.md` and skips a path that is not already a link. Start a new tool session to reload them.

Claude installation links instructions, output styles, and the statusline script into each profile directory, and generates each profile's settings from layered fragments. The base layer sets `autoCompactEnabled` to `false`, which also turns off idle compaction, so the host (T3 Code) or a manual `/compact` decides when a session compacts. MCP configuration is linked to `~/.mcp.json`. The RTK hook compresses Bash output, except in auto and plan mode: there, rewriting a command after the classifier has reviewed it makes Claude Code drop that call and others in the same batch.

- [Claude profiles](claude/PROFILES.md): `cc` (personal, the default), `cw` (work subscription), and `cf` (Foundry) each use their own `CLAUDE_CONFIG_DIR` with separate login, settings, skills, and plugins. `./install.sh link` generates and installs all three.
- [Codex profiles](codex/PROFILES.md): `xp` (personal, `~/.codex`) and `xf` (Foundry, `~/.codex-foundry`) use separate `CODEX_HOME` directories, so the Foundry profile never sees the personal ChatGPT login. The same `./install.sh link` step generates and links the Foundry home.
- Antigravity CLI: `ay` runs `agy --mode auto --sandbox` (classifier-approved tool use with terminal restrictions, not `--dangerously-skip-permissions`); `ayc` continues the last conversation.
- Antigravity settings: `./install.sh link` merges `antigravity/antigravity-settings.json` (Auto mode, theme, sandbox, unlimited prompt history via `historySize: -1`, permission rules; plain `git push` has no explicit `ask` rule, though the sandbox can still prompt for network access; force, delete, mirror, prune, refspec, and pushes naming `main` or `master` are denied; retired push rules are removed from existing installs) into `~/.gemini/antigravity-cli/settings.json` and into each Zerobit Antigravity provider's `antigravity-acp/settings.json`, because Zerobit runs Antigravity with its own `--gemini-dir`. The files stay machine-owned since `agy` rewrites them; tracked keys win, and tracked permission rules are added to local ones. Zerobit creates its provider directory at first Antigravity sign-in, so rerun `link` after signing in on a new machine.
- Antigravity shim: `bin/shims/agy` sits first on `PATH` and merges the same tracked settings into the `--gemini-dir` profile each time T3 Code or Zerobit starts `agy acp`, because both rewrite that profile's `settings.json` with only the sign-in method before every session. Every other `agy` call passes straight through. A T3 Code managed Antigravity runtime or a custom executable path bypasses the shim.
- OpenCode (`oc`): `./install.sh tools` installs it from Homebrew, and `./install.sh link` links `opencode/opencode.json` to `~/.config/opencode/opencode.json`. The rules allow by default, then carry the Claude profiles' shell `ask` and `deny` lists from `claude/settings.base.json`, and deny any shell command that names a protected credential path. Keep the two lists in step when either changes. The directory stays machine-owned because OpenCode writes state there.
- Pi agent (`pi`): `./install.sh link` links each entry in `pi/extensions/` into `~/.pi/agent/extensions/` (or `$PI_CODING_AGENT_DIR/extensions/`) and merges `pi/settings.json` into Pi's `settings.json`, which stays machine-owned because Pi rewrites it. Tracked keys win, except `defaultTools`, which is set only when the local file has none, so a machine's own tool selection is never changed. The tracked setting enables the `codemode` tool.
  - `subq/` adds the `subq` provider for [SubQ](https://subq.ai): Savant (`subq/subq-savant-1.4`, chat, 4M context, OpenAI Chat Completions) and Snap (`subq-snap-1.3`, a decision model reached from `codemode` with `models.classify`). Newer model IDs are discovered from `GET /v1/models` and saved in Pi's model store. Pi starts from the saved list and asks SubQ again only when the list is more than a day old or a refresh is forced (`pi update --models`). An offline start (`--offline`, `PI_OFFLINE=1`) never asks, so it never reads the key. The API key never enters Pi: the extension starts `proxy.mjs`, a child process on `127.0.0.1`, and gives Pi only a random per-session token. For each request the proxy checks that token, allows only `GET /v1/models`, `POST /v1/chat/completions`, and `POST /v1/systemone`, and forwards to `https://api.subq.ai` without following redirects. It runs `op read` for the key on the first request and keeps the key in its own memory until it exits, so 1Password asks once per Pi session, not once per request. If SubQ answers 401 or 403, the proxy drops the key and reads it again on the next request. The extension stops the proxy when Pi quits, reloads, or switches sessions. The key is not logged or written to disk. The 1Password reference defaults to `op://Automation/subq/credential`; set `SUBQ_OP_REF` in `~/.localrc` to use another. Without a signed-in `op`, requests fail with a 502 from the proxy.
  - `statusline.ts` replaces Pi's footer with the Claude Code status line layout (branch, model, cost, lines changed, context gauge, thinking level). `/statusline` toggles it.
- Workflow slash commands (reviews, GitHub/Azure DevOps, security, notes, reading, writing) come from the skills repository through skillctl, not from command files here.

### T3 Code MCP server

`./install.sh link` registers T3 Code's local MCP endpoint, `http://localhost:3773/mcp`, under the name `t3` in each tool, so an agent running outside T3 Code can start and read T3 threads. An existing `t3` entry in a machine-owned file is left alone. The endpoint uses OAuth, and the dotfiles hold no tokens: sign in once per tool on each machine, with T3 Code running, and choose the access level on its approval page.

| Tool | Tracked source | Installed to | One-time sign-in |
| --- | --- | --- | --- |
| Claude Code | `claude/mcp.json` | `~/.mcp.json` (link), enabled in each profile by `claude/settings.base.json` | `claude-personal mcp login t3`, `claude-subscription mcp login t3`, `claude-foundry mcp login t3` |
| Codex (personal) | `codex/profiles/foundry/config.toml` (`[mcp_servers.t3]`) | appended to `~/.codex/config.toml` | `codex mcp login t3` |
| Codex (Foundry) | `codex/profiles/foundry/config.toml` | generated `~/.codex-foundry/config.toml` | `codex-foundry mcp login t3` |
| Copilot CLI | `copilot/mcp-config.json` | merged into `~/.copilot/mcp-config.json` | `/mcp auth t3` in a session |
| Antigravity CLI | `antigravity/mcp_config.json` | merged into `~/.gemini/config/mcp_config.json` | `/mcp` in a session, then authenticate `t3` |

Pi and OpenCode are not registered: Pi's MCP support is unverified, and OpenCode's config is not tracked here.

Sessions inside T3 Code already have the built-in `t3-code` server (`mcp__t3-code__*` tools). They may also load `t3`, which shows the same tools twice; the global policy tells agents to use only the built-in ones there, and `t3` only outside T3 Code.

### Fleet agent orchestration

Agent sessions across Claude Code, Codex, and Copilot are monitored with [Fleet](https://github.com/nicknisi/fleet), Nick Nisi's tmux agent dashboard, installed from his `nicknisi/formulae` Homebrew tap via the Brewfile. The tmux keybindings and sketchybar wiring here (`bin/sketchybar-fleet-watch`, the fleet block in `config/tmux/tmux.conf`) are adapted from [nicknisi/dotfiles](https://github.com/nicknisi/dotfiles) (MIT). `./install.sh link` wires the fleet hooks into each Claude profile and Codex; Copilot is tracked by process discovery. See [Fleet integration](docs/fleet.md).

### Personal skills

Personal skill sources live in [hacker1db/skills](https://github.com/hacker1db/skills). `bin/skillctl` resolves a normal checkout at `~/Developer/skills` or its `main/` worktree, rebuilds the Go CLI for normal invocations, and reuses the last build for completion. Set `SKILLCTL_REPO_DIR` for another checkout. Follow that repository's README for selections and installation.

Dotfiles holds no personal skills; they come from the skills repository through skillctl, which the profile installer runs for each Claude profile.

## Symlinks and themes

`*.symlink` sources map into `$HOME` with a leading dot; `config/*` maps into `~/.config/`. An existing link is retargeted; an existing regular file is replaced only when identical to its source, otherwise left in place with a warning. Nothing is backed up. `~/.gitconfig-local` is always a machine-owned file: an older link to a shared copy is replaced with a local copy of it. `link` may clone or fast-forward clitools and plan-manager and rebuild the `plan` CLI. Before cloning, it looks for an existing checkout of either repository under `~/Developer/<name>` or `~/Developer/*/<name>` whose `origin` matches, and uses it instead. clitools is a private repository: when it cannot be reached, the clone is skipped. plan-manager clones from `PLAN_MANAGER_REPO_URL`, or from the GitHub owner in `git config github.user`; with neither set, the clone is skipped.

```sh
./install.sh theme list
./install.sh theme apply eldritch
./install.sh theme current
./install.sh theme sync
./install.sh theme apply dark-night
./install.sh theme palette
```

The theme script writes tmux, Ghostty, Starship, and sketchybar settings; Neovim keeps its own Eldritch colorscheme. Candidate names come from the terminal/tmux theme files; a listed name does not guarantee a matching theme for every application. These operations can modify tracked configuration.

Dark Night is a separate theme; Eldritch is unchanged. Its source is the zb theme `config/zerobit/themes/dark-night.json` (Calmppuccin Oledppuccin; oklch or hex colors) plus the 16 terminal colors in `config/ghostty/themes/Dark-Night` (from the Calmppuccin Oledppuccin VS Code theme). `./install.sh theme palette` converts them to hex and writes every Dark Night file: the tmux palette (`config/tmux/themes/dark-night.conf`, read by `dark-night-layout.conf`, `bin/tmux-git-status`, and `bin/tmux-pr-chip`), the Ghostty theme, the Starship `palettes.dark-night` block, the sketchybar palette, `config/theme/dark-night.zsh` (fzf and delta), `config/theme/dark-night.palette.json` (read by Neovim), the hunk theme, and the `delta "dark-night"` feature in gitconfig. A second run changes nothing. `theme apply dark-night` then selects it in each tool and in Zerobit; `link` always selects Dark Night in Zerobit. Rex keeps its own copy of the terminal theme; `theme apply` reloads the Rex config and runs its "Import Current Theme" action when the Rex server is running (otherwise run that action from the Rex command palette).

## Validation

```zsh
for f in install.sh install/*.zsh zsh/*.zsh zsh/*.symlink zsh/agent-shell zsh/functions/* bin/tmux-reload-all; do zsh -n "$f" || print -u2 "syntax error: $f"; done
git diff --check
luacheck config/nvim
zsh install/agent-profiles.zsh --check
```

Linking can be rehearsed in a throwaway home with `HOME=$(mktemp -d) zsh install/link.zsh` (links target the checkout that contains the script; an inherited `DOTFILES` is ignored). These checks do not prove a complete fresh-machine install, live provider authentication, or interactive Neovim/tmux behavior. No credentials should be committed; use local configuration and the configured credential providers. CI runs the same `zsh -n` checks and Luacheck, plus a betterleaks secret scan, which fails on any finding.

[evals/agent-failures](evals/agent-failures/README.md) replays recurring agent failures through the Claude Code CLI. Run it when changing the global agent policy, the Claude hooks, or the shell setup agents use. It uses subscription quota and does not run in CI.
