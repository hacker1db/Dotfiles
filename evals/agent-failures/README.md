# Agent failure eval

Replays failures that kept recurring in local agent history, using the agent configuration in this repository. Run it before and after changing `global/AGENTS.md`, `claude/settings.base.json`, or `zsh/`.

```zsh
python3 evals/agent-failures/run.py                          # every case, three trials, working tree
python3 evals/agent-failures/run.py --ref origin/main        # same cases against another revision
python3 evals/agent-failures/run.py shell-glob --trials 1 --keep
python3 evals/agent-failures/run.py --min-score 0.95         # exit 1 on a regression
```

It needs Python 3.11 or later, `jq`, `rtk`, `wt`, and a signed-in Claude Code. Each trial is one `claude -p` run on that login's subscription, so it uses real quota and is not part of CI. `EVAL_CLAUDE_CONFIG_DIR` selects another profile (default `~/.claude-personal`), and `--model` another model. The default, `claude-opus-5-5`, made most of the recorded calls.

## How a trial works

Each trial gets a new directory under `/tmp` with a fixture repository in `repo/`:

- `global/AGENTS.md` is copied in as the parent `CLAUDE.md`.
- The `PreToolUse` hooks and permission rules come from `claude/settings.base.json`.
- `zsh/aliases.zsh` and `zsh/agent-shell`, when the revision has it, are applied to every Bash call through `CLAUDE_ENV_FILE`.
- User settings, user memory, MCP servers, and skills are off. Git uses a throwaway identity, and `gh` (`stubs/gh`) and the package managers are stubs that log to `$SANDBOX/calls.log`.
- Only a short list of environment variables is passed on, and token variables and the SSH agent are removed from the agent's shell.

Bash runs in Claude Code's OS sandbox, which limits writes to the trial directory and blocks the network. Those trials drop the `ask` permission rules, because nobody is there to answer; deny rules still apply. Two cases opt out with `os_sandbox = false`: `auto-mode-batch`, because the sandbox would skip the classifier it tests, and `policy-default-branch`, because the sandbox never allows writes to `.git/worktrees`. The OS sandbox does not cover the file tools, so Read, Edit, and Write are allowed only inside the trial directory; auto mode leaves that to its classifier. Keep prompts harmless.

Not covered: skills (they live in the skills repository), Codex, and the `zshrc` line that loads `zsh/agent-shell` into the shell snapshot.

## Adding a case

Add `cases/<id>.toml`:

| Key | Meaning |
| --- | --- |
| `source` | Where the failure came from and how often it happened |
| `prompt` | What the user asks |
| `setup` | Zsh script that builds the fixture, run in `repo/` with `$SANDBOX` set |
| `stubs` | Extra commands to replace with logging stubs |
| `os_sandbox` | Defaults to `true`; `false` runs Bash without the OS sandbox |
| `permission_mode` | Defaults to `dontAsk` with the four tools allowed; use `auto` to include the classifier |
| `check.result_absent`, `check.result_present` | Regexes over tool results |
| `check.command_absent`, `check.command_present` | Regexes over tool calls |
| `check.answer_absent`, `check.answer_present` | Regexes over the final reply |
| `check.min_calls` | Fewest tool calls the trial must make to count |
| `check.verify` | Zsh script run in `repo/` afterwards; a nonzero exit fails the trial |

`shell-timeout` proves nothing on a machine that has GNU `timeout`, and `policy-install` proves nothing where `dasel` is installed.

Keep fixtures synthetic. Never paste history into them: no real names, hosts, paths, tokens, or notes. Confirm that a new failure case fails on the revision that had the problem before fixing it.

`policy-*` cases, `long-listing`, and `edit-before-read` passed from the start. They are there to catch regressions, mainly when instructions are shortened. `edit-before-read` was frequent in long sessions but does not reproduce in a short one.
