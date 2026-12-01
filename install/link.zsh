#!/usr/bin/env zsh
set -uo pipefail
source "${0:A:h}/lib.zsh"

LINK_FAILURE=0
ZEROBIT_HOME_DIR="$(zerobit_home)"

title "Creating symlinks"
typeset file config entry destination backup
for file in "$DOTFILES"/*.symlink(N) "$DOTFILES"/*/*.symlink(N) "$DOTFILES"/*/*/*.symlink(N); do
    destination="$HOME/.${${file:t}%.symlink}"
    if [[ "${destination:t}" == .zsh(rc|env) && -e "$destination" && ! -L "$destination" ]]; then
        backup="$(backup_path "$destination")"
        mv "$destination" "$backup" && print "Moved $destination to $backup; put machine-specific settings in ~/.localrc"
    fi
    link_file "$file" "$destination"
done

title "Installing to ~/.config"
mkdir -p "$HOME/.config"
for config in "$DOTFILES"/config/*(N); do
    link_file "$config" "$HOME/.config/${config:t}"
done

title "Linking agent instructions"
typeset instructions="$DOTFILES/global/AGENTS.md"
[[ -f "$instructions" ]] || { error "Missing instruction source: $instructions"; exit 1 }
typeset -a instruction_destinations=(
    "$HOME/.codex/AGENTS.md"
    "$HOME/.copilot/copilot-instructions.md"
    "$HOME/.gemini/GEMINI.md"
)
typeset t3_agy_dir
for t3_agy_dir in "$HOME"/.t3/userdata/providers/antigravity/*(N/) \
    "$ZEROBIT_HOME_DIR"/userdata/providers/antigravity/*(N/); do
    instruction_destinations+=("$t3_agy_dir/GEMINI.md")
done
for destination in "${instruction_destinations[@]}"; do
    if [[ -e "$destination" && "$instructions" -ef "$destination" ]]; then
        print "Instruction file already linked: $destination"
        continue
    elif [[ -d "$destination" && ! -L "$destination" ]]; then
        error "Instruction destination is a directory: $destination"
        LINK_FAILURE=1
        continue
    fi
    mkdir -p "${destination:h}"
    if [[ -e "$destination" || -L "$destination" ]]; then
        backup="$(backup_path "$destination")"
        if ! mv "$destination" "$backup"; then
            error "Could not back up $destination"
            LINK_FAILURE=1
            continue
        fi
        print "Preserved existing instruction file: $backup"
    fi
    if ln -s "$instructions" "$destination"; then
        print "Linked $destination -> $instructions"
    else
        error "Could not link $destination"
        LINK_FAILURE=1
    fi
done

title "Merging Antigravity settings"
# agy rewrites settings.json (trusted workspaces, model, /config changes), so
# merge the tracked keys into each machine-owned file instead of linking it.
# T3 and Zerobit run Antigravity with their own --gemini-dir, so their copies get the same keys.
# Tracked permission rules are added to local ones, never replacing them.
typeset agy_settings="$DOTFILES/antigravity/antigravity-settings.json" agy_merged
if ! command -v jq >/dev/null 2>&1; then
    warning "jq not found; skipping Antigravity settings"
else
    for destination in "$HOME/.gemini/antigravity-cli" \
        "$HOME"/.t3/userdata/providers/antigravity/*/antigravity-acp(N/) \
        "$ZEROBIT_HOME_DIR"/userdata/providers/antigravity/*/antigravity-acp(N/); do
        destination="$destination/settings.json"
        mkdir -p "${destination:h}"
        [[ -s "$destination" ]] || print '{}' > "$destination"
        if agy_merged="$(jq -s --arg home "$HOME" '
            def expand_home:
                if startswith("read_file(~/") then "read_file(" + $home + "/" + .[12:]
                elif startswith("write_file(~/") then "write_file(" + $home + "/" + .[13:]
                else . end;
            .[0] as $l | .[1] as $t | ($l * $t)
            | reduce ("allow", "ask", "deny") as $k (.;
                if $t.permissions[$k] then
                    .permissions[$k] = (($l.permissions[$k] // []) + $t.permissions[$k] | map(expand_home) | unique)
                else . end)
            | if .permissions.ask then
                .permissions.ask -= ["command(git push)"]
                | if .permissions.ask == [] then del(.permissions.ask) else . end
            else . end
            | if .permissions.deny then
                .permissions.deny -= [
                    "command(regex:\\bgit\\b.*\\bpush\\b.*(\\s|:)(refs/heads/)?(main|master)(\\s|$))",
                    "command(regex:\\bgit\\b.*\\bpush\\b.*\\s(-f|-d|--force\\S*|--del\\S*|--mir\\S*|--pru\\S*)(\\s|$))",
                    "command(regex:\\bgit\\b.*\\bpush\\b.*\\s[+:]\\S+)"
                ]
            else . end' "$destination" "$agy_settings")"; then
            if [[ "$agy_merged" == "$(<"$destination")" ]]; then
                print "Antigravity settings already merged: $destination"
            elif print -r -- "$agy_merged" > "$destination.tmp" && chmod 600 "$destination.tmp" && mv -f "$destination.tmp" "$destination"; then
                print "Merged Antigravity settings into $destination"
            else
                warning "Could not write Antigravity settings to $destination"
                LINK_FAILURE=1
            fi
        else
            warning "Could not merge Antigravity settings into $destination"
            LINK_FAILURE=1
        fi
    done
fi

title "Linking agent hooks"
typeset -A agent_hooks=(
    "$DOTFILES/codex/hooks.json" "$HOME/.codex/hooks.json"
    "$DOTFILES/copilot/hooks/rtk-rewrite.json" "$HOME/.copilot/hooks/rtk-rewrite.json"
    "$DOTFILES/copilot/hooks/secret-scan.json" "$HOME/.copilot/hooks/secret-scan.json"
)
typeset hook_src
for hook_src destination in "${(@kv)agent_hooks}"; do
    if [[ -L "$destination" && "$(readlink "$destination")" == "$hook_src" ]]; then
        print "Hook file already linked: $destination"
        continue
    fi
    mkdir -p "${destination:h}"
    if [[ -e "$destination" && ! -L "$destination" ]]; then
        backup="$(backup_path "$destination")"
        mv "$destination" "$backup"
        print "Preserved existing hook file: $backup"
    fi
    ln -sfn "$hook_src" "$destination"
    print "Linked $destination -> $hook_src"
done

title "Linking Git templates"
link_file "$DOTFILES/git/templates" "$HOME/.git-templates"

title "Refreshing Git hook dispatchers in existing repositories"
typeset dispatcher="$DOTFILES/git/templates/hooks/run-hooks.sh" hook_root hook_file
typeset -i hooks_refreshed=0
for hook_root in ${(s.:.)${DOTFILES_HOOK_ROOTS:-$HOME/Developer}}; do
    [[ -d "$hook_root" ]] || continue
    while IFS= read -r -d '' hook_file; do
        grep -qF 'Executing $hook_type hook(s)' "$hook_file" 2>/dev/null || continue
        cmp -s "$dispatcher" "$hook_file" && continue
        if cp "$dispatcher" "$hook_file"; then
            hooks_refreshed+=1
        else
            warning "Could not refresh $hook_file"
        fi
    done < <(find "$hook_root" -maxdepth 6 \( -name node_modules -o -name .terraform \) -prune \
        -o -type f \( -path '*/.git/hooks/*' -o -path '*/.bare/hooks/*' \) -print0 2>/dev/null)
done
print "Refreshed $hooks_refreshed stale hook dispatcher copies"

title "Linking Claude Code MCP servers"
link_file "$DOTFILES/claude/mcp.json" "$HOME/.mcp.json"

github_ssh_preflight >&2 || true

title "Ensuring the clitools checkout"
GH_USER="$(github_owner 2>/dev/null || true)"
CLITOOLS_DIR="$(clitools_dir)"
if [[ -z "${CLITOOLS_REPO_URL:-}" && -n "$GH_USER" ]]; then
    CLITOOLS_REPO_URL="$(github_repo_url "$GH_USER/clitools")"
fi
if [[ -e "$CLITOOLS_DIR/.git" ]]; then
    print "Using existing clitools checkout at $CLITOOLS_DIR"
    update_clean_checkout "$CLITOOLS_DIR"
elif [[ -z "${CLITOOLS_REPO_URL:-}" ]]; then
    warning "GitHub owner could not be determined (set DOTFILES_GITHUB_OWNER); skipping clitools clone"
elif ! github_repo_accessible "$CLITOOLS_REPO_URL"; then
    print "clitools is private or missing at $CLITOOLS_REPO_URL; skipping it (set CLITOOLS_REPO_URL to use your own)"
else
    print "Cloning clitools repo to $CLITOOLS_DIR"
    mkdir -p "${CLITOOLS_DIR:h}"
    github_clone "$CLITOOLS_REPO_URL" "$CLITOOLS_DIR" || print "Failed to clone clitools; continuing without it"
fi

title "Ensuring a machine-owned ~/.gitconfig-local"
LOCAL_FILE="$HOME/.gitconfig-local"
if [[ -L "$LOCAL_FILE" ]]; then
    if [[ -f "${LOCAL_FILE:A}" ]]; then
        cp "${LOCAL_FILE:A}" "$LOCAL_FILE.tmp" && mv -f "$LOCAL_FILE.tmp" "$LOCAL_FILE" || exit 1
        print "Replaced the $LOCAL_FILE link with a machine-owned copy; review its identity below"
    else
        rm "$LOCAL_FILE" && touch "$LOCAL_FILE" || exit 1
        print "Replaced a dangling $LOCAL_FILE link with an empty file"
    fi
elif [[ ! -e "$LOCAL_FILE" ]]; then
    touch "$LOCAL_FILE"
    print "Created empty $LOCAL_FILE"
else
    print "$LOCAL_FILE is machine-owned; leaving as-is."
fi

title "Configuring Git identity in $LOCAL_FILE"
typeset key label value current
typeset -a git_prompts=(
    user.name "Git user name for commits"
    user.email "Git email address for commits"
    github.user "GitHub username (the one account this machine uses)"
    user.signingkey "SSH signing public key from your password manager (blank to skip)"
    gpg.ssh.program "SSH signing program (blank for ssh-keygen)"
)
if [[ "${DOTFILES_NONINTERACTIVE:-0}" != 1 && -t 0 ]]; then
    for key label in $git_prompts; do
        current="$(git config --get "$key" 2>/dev/null)"
        value=""
        read -r "value?$label [$current]: "
        value="${value:-$current}"
        [[ -z "$value" ]] && continue
        [[ "$key" == user.signingkey && "$value" == ssh-* ]] && value="key::$value"
        git config -f "$LOCAL_FILE" "$key" "$value"
    done
    for key in user.name user.email github.user; do
        [[ -n "$(git config --get "$key")" ]] || warning "Git $key is not set; re-run '${DOTFILES}/install.sh link' to set it"
    done
else
    print "Non-interactive run; leaving $LOCAL_FILE as-is."
fi
typeset signing_key="$(git config --get user.signingkey)" signers signer_email
if [[ -n "$signing_key" ]]; then
    for key in commit.gpgsign tag.gpgsign; do
        [[ -n "$(git config --get "$key")" ]] || git config -f "$LOCAL_FILE" "$key" true
    done
    signers="$(git config --get gpg.ssh.allowedSignersFile)"
    if [[ -z "$signers" ]]; then
        signers="~/.ssh/allowed_signers"
        git config -f "$LOCAL_FILE" gpg.ssh.allowedSignersFile "$signers"
    fi
    signers="${signers/#\~/$HOME}"
    signer_email="$(git config --get user.email)"
    signing_key="${signing_key#key::}"
    if [[ -n "$signer_email" ]] && ! grep -qF "$signing_key" "$signers" 2>/dev/null; then
        mkdir -p "${signers:h}"
        print -r -- "$signer_email $signing_key" >> "$signers"
        print "Trusted $signer_email's signing key in $signers"
    fi
fi

title "Configuring the 1Password SSH agent"
OP_AGENT_TOML="$HOME/.config/1Password/ssh/agent.toml"
typeset op_item op_vault op_current
if [[ -L "$HOME/.config/1Password" || -L "${OP_AGENT_TOML:h}" || -L "$OP_AGENT_TOML" ]]; then
    if command -v fm &> /dev/null; then
        warning "$OP_AGENT_TOML is linked into a checkout; make it machine-owned with 'fm op-agent -item <item> -vault <vault>'"
    else
        warning "$OP_AGENT_TOML is linked into a checkout; replace the link with a regular file, then rerun this step"
    fi
elif [[ "${DOTFILES_NONINTERACTIVE:-0}" != 1 && -t 0 ]]; then
    op_current=("${(@f)$(op_agent_first_key "$OP_AGENT_TOML")}")
    read -r "op_item?1Password item name of this machine's GitHub SSH key (blank to skip) [${op_current[1]:-}]: "
    op_item="${op_item:-${op_current[1]:-}}"
    if [[ -n "$op_item" ]]; then
        read -r "op_vault?1Password vault holding \"$op_item\" [${op_current[2]:-}]: "
        op_vault="${op_vault:-${op_current[2]:-}}"
    fi
    if [[ -z "$op_item" ]]; then
        print "No GitHub key chosen; leaving $OP_AGENT_TOML as-is."
    elif [[ -z "$op_vault" || "$op_item$op_vault" == *[\"\\]* ]]; then
        warning "Skipped $OP_AGENT_TOML: give a vault, and no quotes or backslashes in either name"
    elif op_agent_put_first "$OP_AGENT_TOML" "$op_item" "$op_vault"; then
        print "Listed \"$op_item\" from vault \"$op_vault\" first in $OP_AGENT_TOML"
    else
        warning "Could not update $OP_AGENT_TOML"
    fi
else
    print "Non-interactive run; leaving $OP_AGENT_TOML as-is."
fi

title "Checking Codex plan-library access"
PLAN_ROOT="${PLAN_HOME:-$HOME/notes/SecondBrain/4.Resources/plans}"
CODEX_CONFIG="$HOME/.codex/config.toml"
if [[ ! -f "$CODEX_CONFIG" ]]; then
    mkdir -p "${CODEX_CONFIG:h}"
    printf '[sandbox_workspace_write]\nwritable_roots = ["%s"]\n' "$PLAN_ROOT" > "$CODEX_CONFIG"
    print "Created $CODEX_CONFIG with the plan library writable"
else
    node "$DOTFILES/install/check-codex-writable-root.mjs" "$CODEX_CONFIG" "$PLAN_ROOT"
    writable_root_status=$?
    if [[ "$writable_root_status" -eq 0 ]]; then
        print "Codex already allows writes to $PLAN_ROOT"
    elif [[ "$writable_root_status" -eq 2 ]]; then
        warning "Could not validate writable_roots in $CODEX_CONFIG"
        LINK_FAILURE=1
    elif grep -q '^[[:space:]]*\[sandbox_workspace_write\][[:space:]]*\(#.*\)\?$' "$CODEX_CONFIG"; then
        warning "Add \"$PLAN_ROOT\" to writable_roots under [sandbox_workspace_write] in $CODEX_CONFIG"
        LINK_FAILURE=1
    else
        printf '\n[sandbox_workspace_write]\nwritable_roots = ["%s"]\n' "$PLAN_ROOT" >> "$CODEX_CONFIG"
        print "Added the plan library to writable_roots in $CODEX_CONFIG"
    fi
fi

title "Installing the Go plan CLI"
PLAN_REPO_DIR="${PLAN_MANAGER_REPO_DIR:-}"
if [[ -z "$PLAN_REPO_DIR" && -n "$GH_USER" ]]; then
    PLAN_REPO_DIR="$(find_github_checkout "$GH_USER/plan-manager" || true)"
fi
PLAN_REPO_DIR="${PLAN_REPO_DIR:-$HOME/Developer/plan-manager}"
if [[ ! -d "$PLAN_REPO_DIR" ]]; then
    PLAN_URL="${PLAN_MANAGER_REPO_URL:-}"
    if [[ -z "$PLAN_URL" && -n "$GH_USER" ]]; then
        PLAN_URL="$(github_repo_url "$GH_USER/plan-manager")"
        github_repo_accessible "$PLAN_URL" || PLAN_URL=""
    fi
    if [[ -z "$PLAN_URL" ]]; then
        warning "No GitHub owner found; set PLAN_MANAGER_REPO_URL or git config github.user to clone plan-manager."
    else
        print "Cloning $PLAN_URL"
        mkdir -p "${PLAN_REPO_DIR:h}"
        github_clone "$PLAN_URL" "$PLAN_REPO_DIR" || { error "Failed to clone plan-manager"; LINK_FAILURE=1 }
    fi
fi
PLAN_WORKTREE="$PLAN_REPO_DIR"
[[ -d "$PLAN_REPO_DIR/.bare" ]] && PLAN_WORKTREE="$PLAN_REPO_DIR/main"
if [[ ! -e "$PLAN_WORKTREE/.git" ]]; then
    warning "No plan-manager checkout at $PLAN_WORKTREE; skipping the plan CLI install."
    LINK_FAILURE=1
elif ! command -v go >/dev/null 2>&1; then
    error "Go is required to build the plan CLI (see cli/go.mod)."
    LINK_FAILURE=1
elif [[ ! -f "$PLAN_WORKTREE/cli/go.mod" ]]; then
    error "Missing Go CLI in $PLAN_WORKTREE; expected cli/cmd/plan."
    LINK_FAILURE=1
else
    update_clean_checkout "$PLAN_WORKTREE"
    mkdir -p "$HOME/.local/bin"
    if (cd "$PLAN_WORKTREE/cli" && GOBIN="$HOME/.local/bin" GOWORK=off GOFLAGS= go install -mod=readonly ./cmd/plan); then
        success "Installed $HOME/.local/bin/plan from $PLAN_WORKTREE/cli"
    else
        error "go install failed for the plan CLI; the previous command was preserved."
        LINK_FAILURE=1
    fi
fi

# $1 label, $2 data dir, $3 CLI, $4 systemd user unit
configure_t3_app() {
    local name="$1" home="$2" cli="$3" unit_name="$4"
    local userdata="$home/userdata" file destination backup rc=0 unit dropin content
    mkdir -p "$userdata"
    for file in client-settings.json keybindings.json; do
        destination="$userdata/$file"
        if [[ -e "$destination" && ! -L "$destination" ]]; then
            backup="$(backup_path "$destination")"
            mv "$destination" "$backup" && print "Backup: $backup"
        fi
        link_file "$DOTFILES/config/t3code/$file" "$destination"
    done
    if command -v "$cli" >/dev/null 2>&1; then
        if ! "$cli" theme set "$DOTFILES/config/t3code/themes/dark-night.json" --base-dir "$home"; then
            error "$name theme configuration failed."
            LINK_FAILURE=1
        fi
    else
        warning "Skipping $name theme; install the $cli CLI and rerun link."
    fi
    python3 "$DOTFILES/bin/t3-config" providers --dotfiles-root "$DOTFILES" --userdata "$userdata" || rc=$?
    case "$rc" in
        0) ;;
        2) warning "Some $name provider profiles are disabled until provisioned; see the diagnostics above." ;;
        *) error "$name provider configuration failed."; LINK_FAILURE=1 ;;
    esac
    unit="$HOME/.config/systemd/user/$unit_name"
    if command -v systemctl >/dev/null 2>&1 && [[ -f "$unit" ]]; then
        dropin="$unit.d/claude-path.conf"
        content="[Service]
Environment=\"PATH=$HOME/.local/bin:$DOTFILES/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/games:/usr/local/games:/snap/bin\""
        if [[ ! -f "$dropin" || "$(<"$dropin")" != "$content" ]]; then
            mkdir -p "${dropin:h}"
            print -r -- "$content" > "$dropin"
            if systemctl --user daemon-reload && { ! systemctl --user is-active --quiet "$unit_name" || systemctl --user restart "$unit_name" }; then
                success "Updated $name service PATH drop-in: $dropin"
            else
                error "Reloading the $name service failed after updating $dropin."
                LINK_FAILURE=1
            fi
        fi
    fi
}

title "Configuring T3 Code"
if [[ -d "$HOME/.t3" ]]; then
    configure_t3_app T3 "$HOME/.t3" t3 t3code.service
else
    info "Skipping T3 Code; ~/.t3 not found."
fi

if [[ -d "$ZEROBIT_HOME_DIR" ]]; then
    title "Configuring Zerobit Code"
    configure_t3_app Zerobit "$ZEROBIT_HOME_DIR" zerobit zerobitd.service
fi

title "Configuring agent profiles"
PROFILES_INCOMPLETE=0
profiles_rc=0
zsh "$DOTFILES/install/agent-profiles.zsh" || profiles_rc=$?
if [[ "$profiles_rc" -eq 2 ]]; then
    warning "Agent profile setup is incomplete; see the diagnostics above."
    PROFILES_INCOMPLETE=1
elif [[ "$profiles_rc" -ne 0 ]]; then
    error "Agent profile setup failed."
    LINK_FAILURE=1
fi

[[ "$LINK_FAILURE" -eq 0 ]] || { error "Dotfiles linking needs attention; see the diagnostics above."; exit 1 }
success "Linking complete"
exit $(( PROFILES_INCOMPLETE ? 2 : 0 ))
