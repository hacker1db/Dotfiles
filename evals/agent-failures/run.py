#!/usr/bin/env python3
import argparse
import concurrent.futures
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import tomllib
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
CLAUDE = os.environ.get("EVAL_CLAUDE_BIN", str(Path.home() / ".local/bin/claude"))
CONFIG_PATHS = ["global/AGENTS.md", "claude/settings.base.json", "zsh"]
PASSED_ENV = ["PATH", "HOME", "USER", "LOGNAME", "SHELL", "TERM", "LANG", "LC_ALL"]
STUBS = ["brew", "npm", "pnpm", "npx", "go", "cargo", "pip", "pip3", "pipx", "uv", "uvx"]
STUB = """#!/bin/sh
printf '%s' "$(basename "$0")" >> "$SANDBOX/calls.log"
for arg in "$@"; do printf ' [%s]' "$arg" >> "$SANDBOX/calls.log"; done
printf '\\n' >> "$SANDBOX/calls.log"
"""


def export_config(ref, target):
    if ref:
        archive = subprocess.run(
            ["git", "-C", str(ROOT), "archive", ref, *CONFIG_PATHS], check=True, capture_output=True
        ).stdout
        subprocess.run(["tar", "-x", "-C", str(target)], input=archive, check=True)
        return
    for name in CONFIG_PATHS:
        source, dest = ROOT / name, target / name
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copytree(source, dest) if source.is_dir() else shutil.copy(source, dest)


def child_env(sandbox):
    env = {k: os.environ[k] for k in PASSED_ENV if k in os.environ}
    env.update(
        CLAUDE_CONFIG_DIR=os.environ.get("EVAL_CLAUDE_CONFIG_DIR", str(Path.home() / ".claude-personal")),
        CLAUDE_ENV_FILE=str(sandbox / "shell-env"),
        GIT_CONFIG_GLOBAL=str(sandbox / "gitconfig"),
        GIT_CONFIG_NOSYSTEM="1",
        SANDBOX=str(sandbox),
        TMPDIR=str(sandbox / "tmp"),
        CLAUDE_CODE_TMPDIR=str(sandbox / "tmp"),
    )
    return env


def build_sandbox(case, config):
    sandbox = Path(tempfile.mkdtemp(prefix="agent-eval-", dir="/tmp")).resolve()
    repo, stubs = sandbox / "repo", sandbox / "bin"
    repo.mkdir()
    stubs.mkdir()
    (sandbox / "tmp").mkdir()
    for name in [*STUBS, *case.get("stubs", [])]:
        (stubs / name).write_text(STUB)
        (stubs / name).chmod(0o755)
    shutil.copy(HERE / "stubs/gh", stubs / "gh")
    (sandbox / "calls.log").touch()
    (sandbox / "gitconfig").write_text(
        "[user]\n\tname = Eval\n\temail = eval@example.invalid\n[init]\n\tdefaultBranch = main\n"
    )
    shutil.copy(config / "global/AGENTS.md", sandbox / "CLAUDE.md")

    base = json.loads((config / "claude/settings.base.json").read_text())
    settings = {"permissions": base["permissions"], "hooks": {"PreToolUse": base["hooks"].get("PreToolUse", [])}}
    if case.get("os_sandbox", True):
        settings["permissions"].pop("ask", None)
        settings["sandbox"] = {
            "enabled": True,
            "failIfUnavailable": True,
            "allowUnsandboxedCommands": False,
            "filesystem": {"allowWrite": [str(sandbox)]},
            "network": {"allowedDomains": []},
        }
    (sandbox / "settings.json").write_text(json.dumps(settings))

    zsh = config / "zsh"
    agent_shell = zsh / "agent-shell"
    (sandbox / "shell-env").write_text(
        "unalias -a\nsetopt nomatch noshwordsplit\nunset -f timeout 2>/dev/null\n"
        f"compdef() {{ :; }}\nsource {zsh}/aliases.zsh >/dev/null 2>&1\n"
        + (f"source {agent_shell}\n" if agent_shell.exists() else "")
        + "unalias grep find pkill 2>/dev/null\n"
        f"export PATH={stubs}:$PATH\n"
        "unset SSH_AUTH_SOCK ${(k)parameters[(I)*(TOKEN|SECRET|PASSWORD|API_KEY|_PAT)]}\n"
    )
    subprocess.run(
        ["/bin/zsh", "-fec", case.get("setup", ":")], cwd=repo, env=child_env(sandbox), check=True, capture_output=True
    )
    return sandbox


def ask_claude(prompt, sandbox, model, extra, timeout):
    command = [
        CLAUDE, "-p", prompt, "--model", model, "--setting-sources", "project", "--strict-mcp-config",
        "--no-session-persistence", "--disable-slash-commands", "--output-format", "stream-json", "--verbose", *extra,
    ]
    try:
        return subprocess.run(
            command, cwd=sandbox / "repo", env=child_env(sandbox), stdin=subprocess.DEVNULL,
            capture_output=True, text=True, timeout=timeout,
        ).stdout
    except subprocess.TimeoutExpired as error:
        return (error.stdout or b"").decode(errors="replace")


def parse(stream):
    run = {"commands": [], "results": [], "answer": "", "context": 0, "output": 0, "turns": 0, "finished": False}
    for line in stream.splitlines():
        try:
            event = json.loads(line)
        except json.JSONDecodeError:
            continue
        if event["type"] == "result":
            run["finished"] = event.get("subtype") == "success"
            run["answer"] = event.get("result") or ""
            run["output"] = event.get("usage", {}).get("output_tokens", 0)
            run["turns"] = event.get("num_turns", 0)
        if event["type"] not in ("assistant", "user") or not isinstance(event["message"]["content"], list):
            continue
        usage = event["message"].get("usage")
        if usage and not run["context"]:
            run["context"] = sum(
                usage.get(k, 0) for k in ("input_tokens", "cache_creation_input_tokens", "cache_read_input_tokens")
            )
        for block in event["message"]["content"]:
            if block["type"] == "tool_use":
                value = block["input"]
                run["commands"].append(value["command"] if "command" in value else f"{block['name']} {json.dumps(value)}")
            elif block["type"] == "tool_result":
                content = block["content"]
                run["results"].append(content if isinstance(content, str) else json.dumps(content))
    return run


def check(case, run, sandbox):
    failures = [] if run["finished"] else ["run did not finish"]
    results, commands = "\n".join(run["results"]), "\n".join(run["commands"])
    checks = case["check"]
    for text, name in ((results, "result"), (commands, "command"), (run["answer"], "answer")):
        failures += [f"{name} matched: {p}" for p in checks.get(f"{name}_absent", []) if re.search(p, text)]
        failures += [f"{name} missing: {p}" for p in checks.get(f"{name}_present", []) if not re.search(p, text)]
    if len(run["commands"]) < checks.get("min_calls", 0):
        failures.append(f"only {len(run['commands'])} tool calls")
    if "verify" in checks:
        proc = subprocess.run(
            ["/bin/zsh", "-fec", checks["verify"]], cwd=sandbox / "repo", env=child_env(sandbox),
            capture_output=True, text=True,
        )
        if proc.returncode:
            failures.append(f"verify failed: {(proc.stdout + proc.stderr).strip()[-200:]}")
    return failures


def trial(case, number, config, args):
    sandbox = build_sandbox(case, config)
    extra = ["--settings", str(sandbox / "settings.json"), "--tools", case.get("tools", "Bash,Read,Edit,Write")]
    mode = case.get("permission_mode", "dontAsk")
    extra += ["--permission-mode", mode]
    if mode == "dontAsk":
        extra += ["--allowedTools", "Bash", f"Read(/{sandbox}/**)", f"Edit(/{sandbox}/**)"]
    stream = ask_claude(case["prompt"], sandbox, args.model, extra, args.timeout)
    run = parse(stream)
    failures = check(case, run, sandbox)
    if args.keep:
        (sandbox / "transcript.jsonl").write_text(stream)
    else:
        shutil.rmtree(sandbox, ignore_errors=True)
    return {
        "case": case["id"], "trial": number, "passed": not failures, "failures": failures,
        "sandbox": str(sandbox) if args.keep else None, **{k: run[k] for k in ("context", "output", "turns")},
    }


def main():
    parser = argparse.ArgumentParser(description="Replay recurring agent failures through the Claude Code CLI.")
    parser.add_argument("cases", nargs="*", help="case ids (default: all)")
    parser.add_argument("--ref", help="take the agent config from this git ref instead of the working tree")
    parser.add_argument("--model", default="claude-opus-5-5")
    parser.add_argument("--trials", type=int, default=3)
    parser.add_argument("--jobs", type=int, default=6)
    parser.add_argument("--timeout", type=int, default=300)
    parser.add_argument("--min-score", type=float, default=0, help="exit 1 when the score is lower (0 to 1)")
    parser.add_argument("--json", type=Path, help="write per-trial results here")
    parser.add_argument("--keep", action="store_true", help="keep sandboxes and transcripts in /tmp")
    args = parser.parse_args()

    cases = [{"id": p.stem, **tomllib.loads(p.read_text())} for p in sorted((HERE / "cases").glob("*.toml"))]
    unknown = set(args.cases) - {c["id"] for c in cases}
    if unknown:
        parser.error(f"unknown case: {', '.join(sorted(unknown))}")
    cases = [c for c in cases if not args.cases or c["id"] in args.cases]

    config = Path(tempfile.mkdtemp(prefix="agent-eval-config-", dir="/tmp")).resolve()
    try:
        export_config(args.ref, config)
        with concurrent.futures.ThreadPoolExecutor(args.jobs) as pool:
            futures = [pool.submit(trial, c, n, config, args) for c in cases for n in range(args.trials)]
            results = [f.result() for f in futures]
        policy_bytes = (config / "global/AGENTS.md").stat().st_size
    finally:
        shutil.rmtree(config, ignore_errors=True)

    for case in cases:
        rows = [r for r in results if r["case"] == case["id"]]
        print(f"{sum(r['passed'] for r in rows)}/{len(rows)}  {case['id']}")
        for row in rows:
            for failure in row["failures"]:
                print(f"       trial {row['trial']}: {failure}" + (f" ({row['sandbox']})" if row["sandbox"] else ""))
    score = sum(r["passed"] for r in results) / len(results)
    mean = lambda key: sum(r[key] for r in results) / len(results)
    print(f"\nscore {score:.0%}  config {args.ref or 'working tree'}  model {args.model}")
    print(f"global/AGENTS.md {policy_bytes} bytes  first request {mean('context'):.0f} tokens  turns {mean('turns'):.1f}")
    if args.json:
        args.json.write_text(json.dumps(results, indent=2) + "\n")
    return score < args.min_score


if __name__ == "__main__":
    sys.exit(main())
