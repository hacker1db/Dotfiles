# Claude Code profiles

Codex CLI profiles (personal ChatGPT and Azure AI Foundry) are in `codex/PROFILES.md`.

Three isolated profiles, each with its own `CLAUDE_CONFIG_DIR`, login, settings, skills, and plugins.

| Profile | Config dir | Command | Aliases | Settings layers |
| --- | --- | --- | --- | --- |
| personal (default) | `~/.claude-personal` | `claude-personal` | `cc`, `ccc` | base + personal + `~/.localrc` |
| work subscription | `~/.claude-subscription` | `claude-subscription` | `cw`, `cwc` | base + subscription + `~/.localrc` |
| Foundry | `~/.claude-foundry` | `claude-foundry` | `cf`, `cfc` | base + foundry + `~/.localrc` + resource + local autoMode |

`zsh/zshenv.symlink` exports `CLAUDE_CONFIG_DIR=~/.claude-personal`, so plain `claude` and `skillctl` use personal. The `bin/claude-*` wrappers override it for one launch and always run the native `~/.local/bin/claude`. GUI apps don't read `zshenv`; point them at a wrapper.

## Where everything lives

Use these absolute paths from GUI apps and other tools (such as Zerobit Code) that don't load the shell.

| What | Path |
| --- | --- |
| Claude Code binary (native, auto-updating) | `~/.local/bin/claude` |
| Personal launcher | `~/Developer/dotfiles/main/bin/claude-personal` |
| Work subscription launcher | `~/Developer/dotfiles/main/bin/claude-subscription` |
| Foundry launcher | `~/Developer/dotfiles/main/bin/claude-foundry` |
| Profile config dirs | `~/.claude-personal`, `~/.claude-subscription`, `~/.claude-foundry` |
| Generated settings (ignored by Git, mode 600) | `~/Developer/dotfiles/main/claude/.local/profiles/{personal,subscription,foundry}.json` |
| Shared settings layer (committed) | `~/Developer/dotfiles/main/claude/settings.base.json` |
| Profile settings and hooks (committed) | `~/Developer/dotfiles/main/claude/profiles/{personal,subscription,foundry}/{settings.json,hooks/}` |
| Foundry resource | `ANTHROPIC_FOUNDRY_RESOURCE` in `~/.localrc` → `~/OneDrive*/Personal/.localrc`; without it, the installer still creates `~/.claude-foundry` (so `cf` resolves) and prints a note; rerun after setting it |
| Machine-local settings (work hooks, MCP, plugins, model) | `CLAUDE_SETTINGS_JSON` and `CLAUDE_SETTINGS_JSON_{PERSONAL,SUBSCRIPTION,FOUNDRY}` in `~/.localrc`; see [Machine-local settings](#machine-local-settings) |
| Local autoMode input | `~/.config/claude-code/automode.json` (falls back to `foundry-automode.json`) |
| MCP servers (all profiles) | `~/.mcp.json` → `~/Developer/dotfiles/main/claude/mcp.json` |
| Installer | `~/Developer/dotfiles/main/install/agent-profiles.zsh` (also installs the Codex Foundry home) |

Each profile dir contains:

- `settings.json`: a symlink to that profile's generated settings
- symlinks to the dotfiles copies of `CLAUDE.md`, `AGENTS.md`, `output-styles/` and `statusline-command.sh`
- `hooks/`: a symlink to `claude/profiles/<profile>/hooks`
- `skills/` and `agents/`: real dirs of links managed by skillctl
- `plugins/`: plugins installed for that profile only
- login credentials and history, which Claude writes itself

There are two ways for a tool to select a profile:

1. Run a launcher as the Claude binary. This is the simplest option and needs no environment setup.
2. Run `~/.local/bin/claude` with `CLAUDE_CONFIG_DIR` set to the profile dir.

When Zerobit Code's `userdata/settings.json` exists, the installer points each Zerobit Code Claude instance at its profile: an instance whose home mentions `.claude-<profile>` gets that home and the `bin/claude-<profile>` launcher, and the default instance with no home (or `~/.claude`) becomes personal, like `cc`. `--check` reports drift. Restart Zerobit Code afterwards.

The Foundry profile also needs a working `az login`. Its resource and model come from its settings file, not from the environment.

`~/.claude`, the legacy config dir, was removed on 2026-10-18. Dotfiles never writes there. If it reappears, a session was launched without `CLAUDE_CONFIG_DIR`.

## Install

`./install.sh link` runs `install/agent-profiles.zsh` as its final step, which sets up the Codex Foundry home (see `codex/PROFILES.md`) as well and, for Claude:

- links `~/.localrc` to `~/OneDrive*/Personal/.localrc` when a OneDrive dir exists (fails on two dirs or an unsynced file); without OneDrive, the existing `~/.localrc` is used as is
- merges the layers with jq into ignored `claude/.local/profiles/<profile>.json` (mode 600), linked as `~/.claude-<profile>/settings.json` (dir mode 700), and backs up an unmanaged `settings.json` once
- links `CLAUDE.md`, `AGENTS.md`, `output-styles/`, `statusline-command.sh` into each profile
- links `claude/profiles/<profile>/hooks` as `~/.claude-<profile>/hooks`
- creates real `skills/` and `agents/` dirs filled by `CLAUDE_CONFIG_DIR=<dir> skillctl sync --global`, removing any leftover `agents` symlink first
- adds the declared marketplaces and installs the declared plugins per profile

Foundry reads `ANTHROPIC_FOUNDRY_RESOURCE` from the environment, or from `~/.localrc`. Rerun the installer after changing it. `~/.config/claude-code/automode.json` (or `foundry-automode.json`) contributes only `autoMode.environment`. Layers that contain `apiKeyHelper` or API keys or tokens are rejected.

```sh
zsh install/agent-profiles.zsh --check         # read-only audit
zsh install/agent-profiles.zsh --skip-foundry  # leave Claude and Codex Foundry untouched
```

Exit codes: 0 means ready, 1 means a hard error (credentials, `.localrc` layout, symlinked dirs), and 2 means incomplete (no Foundry resource, stale state, or inherited `ANTHROPIC_*`/`CLAUDE_CODE_USE_*` variables, which are reported by name only). A `CLAUDE_CODE_USE_*` flag set to `0`, `false`, `no` or `off` is ignored, except `CLAUDE_CODE_USE_FOUNDRY` while Foundry is managed, because it would turn off the Foundry profile's provider.

## Layers

- `settings.base.json`: shared plugins, `enabledMcpjsonServers` (playwright and t3 from `~/.mcp.json`), 365-day session retention (`cleanupPeriodDays`), `permissions.defaultMode: auto`, deny rules, statusline.
- `profiles/personal/settings.json`: personal-only plugins (vercel, todoist).
- `profiles/subscription/settings.json`: settings for the work subscription only.
- `profiles/foundry/settings.json`: Foundry provider and deployment model defaults. Uses `opus` (the configured Opus 4.8 deployment) for auto mode compatibility; `opusplan` would select the unsupported Sonnet 4.6 deployment during execution.

Work security tooling is never configured in this repository. Its hooks, MCP servers, and git `core.hooksPath` entries live in machine-local config outside version control (for example `~/.gitconfig-local`, `~/.copilot/hooks/`, or the `~/.localrc` settings below).

Hooks are per profile. Put the script in `claude/profiles/<profile>/hooks/` and register it in that profile's `settings.json` under `hooks`, with a command such as `~/.claude-<profile>/hooks/<script>.sh`. When layers merge, `hooks` arrays concatenate per event and `enabledMcpjsonServers` arrays union, so a profile layer adds to the base instead of replacing it.

The generated files also pin the provider: Foundry sets `CLAUDE_CODE_USE_FOUNDRY=1`, while personal and subscription set it to `0` and add `forceLoginMethod: claudeai`. All three set Bedrock and Vertex to `0`.

## Machine-local settings

When `~/.localrc` exists, the installer sources it in a subshell and merges these optional variables over the committed layers, so the machine wins:

| Variable | Applies to |
| --- | --- |
| `CLAUDE_SETTINGS_JSON` | every profile |
| `CLAUDE_SETTINGS_JSON_PERSONAL`, `_SUBSCRIPTION`, `_FOUNDRY` | that profile, after `CLAUDE_SETTINGS_JSON` |

Each value must be a JSON object in settings format. Scalars such as `model` replace the committed value, objects merge, `hooks` concatenate per event with duplicates dropped, and `enabledMcpjsonServers` arrays union. Hooks are allowed because `~/.localrc` is already shell code that runs in every Zsh session, so this is where machine-local work hooks belong. The installer rejects a value that sets `permissions`, `apiKeyHelper`, or `env.ANTHROPIC_BASE_URL`, so `~/.localrc` cannot loosen the permission rules or redirect API traffic. The provider pins below and the credential check still apply, so it cannot switch a profile's provider or add API keys either. Without `~/.localrc`, or without the variables, only the committed layers are used. Rerun `./install.sh link` after changing them.

```zsh
IFS= read -r -d '' CLAUDE_SETTINGS_JSON <<'JSON' || true
{
  "hooks": {
    "PreToolUse": [
      { "matcher": "Bash", "hooks": [{ "type": "command", "command": "work-precommit-hook claude", "timeout": 300 }] }
    ]
  }
}
JSON
IFS= read -r -d '' CLAUDE_SETTINGS_JSON_FOUNDRY <<'JSON' || true
{ "enabledMcpjsonServers": ["work-mcp"], "model": "opus" }
JSON
```

## First use

1. `cc` and `cw`: log in to the personal and the work claude.ai account. Then run `/status`, quit, relaunch, and check that `/status` shows the same account.
2. `cf`: needs `az login`. In `/status`, confirm the provider is Foundry and the resource is correct. Confirm auto mode works.
3. Open all three at once and check that each `/status` stays distinct.

Claude Console (API-key) logins are stored outside `CLAUDE_CONFIG_DIR`, so they are not isolated. Profiles isolate config and auth, not the filesystem, so use separate worktrees when concurrent sessions edit one repo.

## Checks

```sh
zsh -n install/agent-profiles.zsh
zsh install/agent-profiles.zsh --check
```

## Rollback

Revert the dotfiles commits, rerun `./install.sh link`, and launch plain `claude` with `CLAUDE_CONFIG_DIR` unset. `~/.claude` stays intact until the profiles are verified.
