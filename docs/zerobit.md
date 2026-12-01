# Zerobit Code configuration (zb)

Dotfiles configure Zerobit Code, the `zerobit` fork of T3 Code, and nothing else. Stock T3 Code (`t3`, `~/.t3`) is not customized by dotfiles: it runs with its own defaults. The zb commands (`zbm`, `zb-config`, and the Neovim `:Zb*` commands) drive Zerobit only.

Zerobit's data directory is `$ZEROBIT_HOME`, else `~/Library/Application Support/Zerobit Code` on macOS and `${XDG_DATA_HOME:-~/.local/share}/zerobit-code` on Linux. Its `userdata/` holds `client-settings.json`, `settings.json`, and `keybindings.json`. Zerobit reads `ZEROBIT_*` variables and ignores `T3CODE_*`. When the data directory does not exist, `install/link.zsh` skips Zerobit silently.

The JSON files in `config/zerobit/` are the current configuration format. Lua configuration for Zerobit is coming and will later replace them.

## Linked files

`config/zerobit/client-settings.json` and `config/zerobit/keybindings.json` are symlinked into Zerobit's `userdata/` by `install/link.zsh`. Changes made in Zerobit land directly in the checkout; review them with `git diff -- config/zerobit` before committing. An existing regular file is replaced by the link only when its content matches; otherwise it is left in place with a warning, and no backup is made. Zerobit may also write local state such as onboarding timestamps or favorites into `client-settings.json`. `bin/dotfiles-use` retargets these links when you switch checkouts.

`settings.json` is not linked. It holds provider credentials, binary paths, worktree directories, and per-machine provider entries. Do not commit it or the `userdata/secrets/` directory.

## Shared theme

Zerobit uses Dark Night (`config/zerobit/themes/dark-night.json`). `./install.sh link` (also run by `all`) publishes it into Zerobit's `userdata/themes/` and selects it as the environment theme with `zerobit theme set`. `./install.sh theme apply dark-night` does the same. Connected desktop and web clients follow the selection; mobile does not follow the environment default.

The theme file is copied through Zerobit's CLI, not symlinked. Each link run reapplies Dark Night, including when another theme was selected. If the `zerobit` CLI is unavailable, link warns and skips theme setup; install the CLI and rerun link.

To apply only the theme from this checkout:

```zsh
zerobit theme set "$PWD/config/zerobit/themes/dark-night.json" --base-dir "$HOME/Library/Application Support/Zerobit Code"
```

`config/zerobit/themes/eldritch-tmux-nvim.json` is the earlier Eldritch theme; it is kept but no longer selected.

## Dark Night theme

`config/zerobit/themes/dark-night.json` is the Calmppuccin Oledppuccin theme, stored as given except for its `id`. After changing it, run `./install.sh theme palette` to regenerate the matching tmux, Ghostty, Starship, sketchybar, shell, Neovim, hunk, and delta colors, then `./install.sh theme apply dark-night`, and commit the JSON with the generated files.

## Service PATH drop-in (Linux)

When Zerobit runs as the systemd user service `zerobitd.service`, it resolves provider binaries (`claude`, `claude-personal`, `grok`, ...) against the service's own `PATH`, not the interactive shell's. `install/link.zsh` maintains the drop-in `~/.config/systemd/user/zerobitd.service.d/claude-path.conf` so the service PATH contains `~/.local/bin` and this checkout's `bin/`. The drop-in is regenerated only when its content is wrong, and the service is reloaded and restarted only on a change. The step is skipped when `systemctl` or the unit file is absent.

## Provider profiles during installation

`./install.sh link` links the UI files above and runs `bin/zb-config providers`, which updates only `providerInstances` in Zerobit's `settings.json`. Quit Zerobit Code and stop any standalone server using that directory before running installation. `install/agent-profiles.zsh` then points the Claude and Codex instances at their profile homes, and `--check` reports drift.

| zb instance | Profile source |
| --- | --- |
| `claudeAgent` (Claude personal) | `~/.claude-personal/settings.json` |
| `dotfiles-claude-subscription` | `~/.claude-subscription/settings.json` |
| `dotfiles-claude-foundry` | `~/.claude-foundry/settings.json` |
| `codex` | `~/.codex/config.toml` |
| `dotfiles-codex-home-foundry` | `~/.codex-foundry/config.toml` |

Claude entries come from the definitions under `claude/profiles/`. Each Claude instance runs the profile's launcher (`claude-<profile>` from this checkout's `bin/`) with `homePath` `~/.claude-<profile>`, matching what `install/agent-profiles.zsh` checks, so the two steps agree and `settings.json` is written only when something changed. Codex entries use the discovered executable, explicit `homePath`, `setupMode: existing`, and no shadow home, so they reuse the local CLI configuration and authentication. A Codex home with a profile under `codex/profiles/` and a `bin/codex-<name>` launcher (Foundry) uses that launcher and `~/.codex-<name>`.

`config/zerobit/profiles.json` declares additional Codex homes, including the Foundry placeholder. Paths beginning with `~/` expand at installation time, so no machine username is committed. Existing `~/.codex-*` and `~/.codex_*` homes with `config.toml` are also discovered. Duplicate normalized names fail before any write.

A missing settings file or executable creates a disabled entry. `bin/zb-config providers` and `--check` return status 2 for that; `link.zsh` only warns. Readiness checks files and executables; it does not verify login, model access, or API connectivity. Codex named `*.config.toml` files are discovered as disabled placeholders, because Codex's `app-server` rejects `--profile`; use separate Codex homes.

```sh
bin/zb-config providers --dry-run
bin/zb-config providers
bin/zb-config providers --check
bin/zb-config providers --userdata /path/to/userdata
```

Setup merges the managed driver, label, enabled state, binary/home paths and launch settings, while preserving credentials, other per-provider options, other providers, and the current default model selection. Removing a profile definition does not delete its old entry; remove retired entries in Zerobit explicitly.

## Releasing stock T3 Code

Earlier versions of these dotfiles also customized stock T3 Code. Each link run now undoes that, once:

- Links in `~/.t3/userdata` (`client-settings.json`, `keybindings.json`, and `providers/antigravity/*/GEMINI.md`) that point into a dotfiles checkout are removed, so T3 falls back to its own defaults on its next start. Their content stays in Git, so no backup is made.
- The dotfiles-generated `~/.config/systemd/user/t3code.service.d/claude-path.conf` drop-in is removed (Linux), and the stale `~/.config/t3code` link is removed.
- Real files are never changed. The step only reports what dotfiles wrote into them earlier: the `providerInstances` entries and `defaultTheme` in `~/.t3/userdata/settings.json`, the published `themes/*.json`, and merged Antigravity `settings.json` files. Reset those in T3 Code if you do not want them.

A second run finds nothing to remove and changes nothing.
