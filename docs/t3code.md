# T3 Code configuration

T3 reads `~/.t3/userdata/client-settings.json`, `~/.t3/userdata/settings.json`, and `~/.t3/userdata/keybindings.json`.

## Zerobit Code

Zerobit Code is a fork that installs side by side with stock T3. Its data directory is `$ZEROBIT_HOME`, else `~/Library/Application Support/Zerobit Code` on macOS and `${XDG_DATA_HOME:-~/.local/share}/zerobit-code` on Linux. Its `userdata/` has the same layout as `~/.t3/userdata`. Zerobit reads `ZEROBIT_*` variables and ignores `T3CODE_*`.

When that directory exists, `install/link.zsh` repeats every step on this page for it, in addition to the stock steps: it links the two UI files, runs `zerobit theme set … --base-dir <data dir>` when `zerobit` is on `PATH`, runs `bin/t3-config providers --userdata <data dir>/userdata`, links and merges the Antigravity provider files, and maintains the `zerobitd.service` PATH drop-in on Linux when that unit file exists. Without the directory it skips Zerobit silently. `install/agent-profiles.zsh` checks and repairs the Claude and Codex instances in both `settings.json` files, and `bin/dotfiles-use` retargets both sets of links. Run `bin/t3-config providers --zerobit` to reconcile only Zerobit.

## Linked files

`config/t3code/client-settings.json` and `config/t3code/keybindings.json` are symlinked into `~/.t3/userdata/` by `install/link.zsh`. Changes made in T3 land directly in the checkout; review them with `git diff -- config/t3code` before committing. An existing regular file is moved to a timestamped `.backup.*` copy before the link is created. T3 may also write local state such as onboarding timestamps or favorites into `client-settings.json`.

`settings.json` is not linked. It holds provider credentials, binary paths, worktree directories, and per-machine provider entries. Do not commit it or the `~/.t3/userdata/secrets/` directory.

## Shared theme

T3 uses Dark Night (`config/t3code/themes/dark-night.json`). `./install.sh link` (also run by `all`) publishes it into `~/.t3/userdata/themes/` and selects it as the environment theme using `t3 theme set`. Connected desktop and web clients follow the selection; mobile does not follow the environment default.

The theme file is copied through T3's CLI, not symlinked. `settings.json` remains machine-local, and T3 preserves its other settings. Each link run reapplies Dark Night through T3, including when another theme was selected. If the CLI is unavailable, link warns and skips theme setup; install the CLI and rerun link.

To apply only the theme from this checkout:

```zsh
t3 theme set "$PWD/config/t3code/themes/dark-night.json" --base-dir "$HOME/.t3"
```

Pull the dotfiles changes on each machine, then run the theme command or the normal link step. `config/t3code/themes/eldritch-tmux-nvim.json` is the earlier Eldritch theme; it is kept but no longer selected. Commit the palette JSON, never the machine-local `settings.json` or secrets directory.

## Dark Night theme

`config/t3code/themes/dark-night.json` is the Calmppuccin Oledppuccin T3 theme, stored as given except for its `id`. After changing it, run `./install.sh theme palette` to regenerate the matching tmux, Ghostty, Starship, sketchybar, shell, Neovim, hunk, and delta colors, then `./install.sh theme apply dark-night`, and commit the JSON with the generated files.

## Service PATH drop-in (Linux)

When the T3 server runs as the systemd user service `t3code.service`, it resolves provider binaries (`claude`, `claude-personal`, `grok`, ...) against the service's own `PATH`, not the interactive shell's. `install/link.zsh` maintains the drop-in `~/.config/systemd/user/t3code.service.d/claude-path.conf` so the service PATH contains `~/.local/bin` and this checkout's `bin/`. The drop-in is regenerated only when its content is wrong, and the service is reloaded and restarted only on a change. The step is skipped when `systemctl` or the unit file is absent (macOS, or T3 not installed as a service).

After installing a new provider CLI, rerun `./install.sh link` or restart the service so a fresh process sees it.

## Provider profiles during installation

`./install.sh link` (and `./install.sh all`) links the UI files above and runs `bin/t3-config providers`, which updates only `providerInstances` in `~/.t3/userdata/settings.json`. `link.zsh` skips this step when `~/.t3` does not exist. Quit T3 and stop any standalone server using that directory before running installation.

| T3 instance | Profile source |
| --- | --- |
| `claudeAgent` (Claude personal) | `~/.claude-personal/settings.json` |
| `dotfiles-claude-subscription` | `~/.claude-subscription/settings.json` |
| `dotfiles-claude-foundry` | `~/.claude-foundry/settings.json` |
| `codex` | `~/.codex/config.toml` |
| `dotfiles-codex-home-foundry` | `~/.codex-foundry/config.toml` |

Claude entries come from the definitions under `claude/profiles/`. T3 runs the native `~/.local/bin/claude` with each profile's `homePath`, which T3 maps to `CLAUDE_CONFIG_DIR`. This selects the same settings/login context as the shell launchers without depending on interactive shell initialization. Codex entries use the discovered executable, explicit `homePath`, `setupMode: existing`, and no shadow home. They reuse the local CLI configuration and authentication instead of T3-managed authentication.

`config/t3code/profiles.json` declares additional Codex homes, including the Foundry placeholder. Paths beginning with `~/` expand at installation time, so no machine username is committed. Existing `~/.codex-*` and `~/.codex_*` homes with `config.toml` are also discovered. Duplicate normalized names fail before any write.

A missing settings file or executable creates a disabled T3 entry. `bin/t3-config providers` and `--check` return status 2 for that; `link.zsh` only warns, and skips provider setup entirely when `~/.t3` does not exist. After provisioning the profile, rerun setup to enable its entry. Readiness here checks files and executables; it does not verify login, model access, or API connectivity. Claude Foundry still needs its resource settings and Azure login. `install/agent-profiles.zsh` provisions `~/.codex-foundry/config.toml`; this integration does not invent a resource, deployment name, or credential.

Codex named `*.config.toml` files are discovered as disabled placeholders. Codex CLI 0.164.0 rejects `--profile` for `app-server`, the transport used by this T3 build, even though [named profiles are supported for Codex runtime commands](https://learn.chatgpt.com/docs/config-file/config-advanced#profiles). Use separate Codex homes for T3. The diagnostic explains this limitation instead of generating invalid launch arguments.

```sh
bin/t3-config providers --dry-run
bin/t3-config providers
bin/t3-config providers --check
```

Setup merges the managed driver, label, enabled state, binary/home paths and launch settings, while preserving credentials, other per-provider options, other providers, and the current default model selection. T3's own thread/model choices can override CLI model defaults; existing threads are not rewritten. Custom deployment models may still need to be selected in T3. Configured provider entries are refreshed on each install. Removing a profile definition does not delete its old T3 entry or history; remove retired entries in T3 explicitly.
