# zb from Neovim and tmux

Start, message, steer, stop, and read Zerobit Code agent threads without opening the desktop app. Both front ends shell out to the `zerobit` CLI, which talks to the running Zerobit server, so threads also show up in the desktop and mobile apps. They drive Zerobit only; stock T3 Code is not driven by dotfiles.

| Piece | Path |
| --- | --- |
| Neovim module | `config/nvim/lua/zb/init.lua` |
| lazy.nvim spec and keymaps | `config/nvim/lua/plugins/extra/zb.lua` |
| Shell and tmux front end | `bin/zbm` |
| tmux bindings | `config/tmux/tmux.conf` (zb block under the fleet popup) |

The names are lowercase `zb` everywhere except the Neovim user commands, which Vim requires to start with an uppercase letter: `:ZbStart`, `:ZbSend`, and so on.

## Choosing the CLI (`ZEROBIT_CLI`)

Both front ends run `$ZEROBIT_CLI`, or `zerobit` if it is unset. The value may include arguments; a leading `~` is expanded. In Neovim, `opts.cmd` in the lazy spec (a string or a list) overrides the environment variable. To use a source checkout:

```sh
export ZEROBIT_CLI="node ~/Developer/osc/t3code/feat-hacker1db-all/apps/server/src/bin.ts"
```

A source build only works when the running server is the same version. Otherwise `project …` commands stop with `ServerOwnsDatabaseError` because the CLI would change the database schema. Thread commands go through the running server, not the database.

For tmux, set the variable where the tmux server can see it, for example `tmux set-environment -g ZEROBIT_CLI "node …/bin.ts"`, or export it before tmux starts.

## Choosing the home (`ZEROBIT_BASE_DIR`) and start flags (`ZB_START_ARGS`)

To drive a Zerobit server other than the default data directory, set `ZEROBIT_BASE_DIR`. Both front ends pass it to the CLI as `ZEROBIT_HOME` and drop any inherited `T3CODE_*` variables, which Zerobit ignores. In Neovim, `opts.base_dir` overrides the variable. The last-thread state keys for a non-default home are prefixed with the home's real path, so thread ids from different homes never mix.

`ZB_START_ARGS` (Neovim: `opts.start_args`, a string or a list) adds flags to every `zerobit thread start`, for example `--provider claudeAgent --model claude-haiku-5-5`.

## Projects and the last thread

The project is the Zerobit project whose workspace root contains the current file's Git root (Neovim) or the current directory (`zbm`, which tmux runs at the pane's path). Neovim lists projects with `zerobit project list`; `zbm` reads Zerobit's state database first and uses `project list` as the fallback. When neither works, the Git root is passed to `zerobit` as the project. When projects can be listed and none matches, you are asked whether to add the Git root with `zerobit project add`.

The last thread used in each project is kept in `~/.local/state/zerobit-cli/last-threads.json`, keyed by the project's real workspace root. Neovim and tmux share it. Starting, picking, showing, or messaging a thread makes it the last thread. Pickers list it first with a ★.

## Neovim

| Command | Keys | Does |
| --- | --- | --- |
| `:ZbStart [msg]` | `<leader>Tn` (normal, visual) | Start a thread in this project, then open its transcript |
| `:ZbStart!` | `<leader>TN` | Same, in a new worktree; asks for the base ref and branch |
| `:ZbSend [msg]` | `<leader>Ts` (normal, visual) | Send to the last thread (queued after a running turn) |
| `:ZbSend!` | `<leader>TS` | Pick the thread first |
| `:ZbSteer [msg]` | `<leader>Te` (normal, visual) | Steer the last thread's running turn |
| `:ZbSteer!` | `<leader>TE` | Pick the thread first |
| `:ZbStop` | `<leader>Tx` | Stop the last thread |
| `:ZbStop!` | `<leader>TX` | Pick the thread first |
| `:ZbShow [id]` | `<leader>To` | Open the last thread's transcript (or thread `id`) |
| `:ZbShow!` | `<leader>TO` | Pick the thread first |
| `:ZbThreads` | `<leader>Tt` | Pick a thread in this project, then show, send, steer, restart, stop, copy its id, or open it in the browser |
| `:ZbThreads!` | `<leader>TT` | Pick the project first |
| `:ZbProviders [flags]` | `<leader>Tp` | List the project's provider instances; pick one to allow, block, inherit, or allow only that one. With flags, such as `--allow codex --deny claudeAgent`, they go straight to `zerobit project providers` |

`<leader>` is `;`. Without a message argument, a compose float opens. Submit with `<C-s>`, `:w`, or `<CR>` in normal mode; cancel with `q` or `<Esc>`. A visual selection is added below the cursor as a fenced block with a `path:line` header, so you type the instruction above it. When no last thread is known, the plain commands open the picker. Notifications are titled `zb`.

The transcript buffer (`zerobit://<thread id>`, markdown) shows the status, provider, model, worktree, and the latest 20 messages. It refreshes every 3 seconds while it is visible and a turn is preparing, queued, starting, running, or waiting. Keys: `r` refresh, `a` cycle auto-refresh (while running, always, off), `s` send, `S` steer, `x` stop, `q` close. Commands run from the transcript buffer use that thread's project.

Options (`opts` in `plugins/extra/zb.lua`): `cmd`, `base_dir`, `start_args`, `messages` (20), `refresh_ms` (3000, 0 turns it off), `open_on_start` (true), `show_split` (`"botright vsplit"` or `"float"`), `timeout` (120000 ms), `state_file`.

## tmux

| Keys | Does |
| --- | --- |
| `prefix A` | zb menu: start (`s`), send (`m`), steer (`e`), stop (`x`), watch in a popup (`w`), watch in a new window (`W`), fzf menu (`f`) |
| `prefix C-t` | Start a thread in the pane's directory |

Every action runs `bin/zbm` in a popup at `#{pane_current_path}` with `ZBM_POPUP=1`, which uses the whole popup for fzf and waits for a key before closing on an error or result. Without a thread argument, the picker lists the threads of the directory's project, or every project outside one, with a `zerobit thread show` preview. Message prompts are one line; leave it empty to write the message in `$EDITOR`. The watch view re-runs `zerobit thread show` every 3 seconds (`ZBM_INTERVAL`) with the latest 15 messages (`ZBM_WATCH_MESSAGES`). In it, `s` sends, `e` steers, `x` stops, `r` refreshes, and `q` quits.

The same commands work outside tmux, next to the project, worktree, and model commands (`zbm help` lists them all):

```sh
zbm start ~/Developer/project      # or: send | steer | stop | watch | window | menu
zbm watch <thread-id>
zbm worktree new feat/x --base main
```

Project and thread lists come from Zerobit's state database, opened read-only, and fall back to `zerobit project list` and `zerobit thread list` when it cannot be read. Actions always go through the CLI. `zsh/functions/_zbm` completes live project ids, thread ids and model slugs.
