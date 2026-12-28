#!/usr/bin/env zsh
set -uo pipefail
source "${0:A:h}/lib.zsh"

LINK_FAILURE=0
ZEROBIT_HOME_DIR="$(zerobit_home)"

title "Creating symlinks"
typeset file config entry destination
for file in "$DOTFILES"/*.symlink(N) "$DOTFILES"/*/*.symlink(N) "$DOTFILES"/*/*/*.symlink(N); do
    destination="$HOME/.${${file:t}%.symlink}"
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
typeset zb_agy_dir
for zb_agy_dir in "$ZEROBIT_HOME_DIR"/userdata/providers/antigravity/*(N/); do
    instruction_destinations+=("$zb_agy_dir/GEMINI.md")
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
    link_file "$instructions" "$destination"
done

title "Merging Antigravity settings"
typeset agy_settings="$DOTFILES/antigravity/antigravity-settings.json" agy_filter="$DOTFILES/antigravity/merge-settings.jq" agy_merged
if ! command -v jq >/dev/null 2>&1; then
    warning "jq not found; skipping Antigravity settings"
else
    for destination in "$HOME/.gemini/antigravity-cli" \
        "$ZEROBIT_HOME_DIR"/userdata/providers/antigravity/*/antigravity-acp(N/); do
        destination="$destination/settings.json"
        mkdir -p "${destination:h}"
        [[ -s "$destination" ]] || print '{}' > "$destination"
        if agy_merged="$(jq -s --arg home "$HOME" -f "$agy_filter" "$destination" "$agy_settings")"; then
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

title "Linking OpenCode config"
typeset opencode_dir="$HOME/.config/opencode" opencode_target
if [[ -L "$opencode_dir" && ! -e "$opencode_dir" ]]; then
    opencode_target="$(readlink "$opencode_dir")"
    if [[ "$opencode_target" == */config/opencode ]] && rm "$opencode_dir"; then
        print "Removed stale link $opencode_dir (-> $opencode_target)"
    fi
fi
if [[ -L "$opencode_dir" ]]; then
    warning "Left $opencode_dir in place: it is a link, so the OpenCode config was not linked"
else
    mkdir -p "$opencode_dir"
    link_file "$DOTFILES/opencode/opencode.json" "$opencode_dir/opencode.json" || LINK_FAILURE=1
fi

title "Linking agent hooks"
typeset -A agent_hooks=(
    "$DOTFILES/codex/hooks.json" "$HOME/.codex/hooks.json"
    "$DOTFILES/copilot/hooks/rtk-rewrite.json" "$HOME/.copilot/hooks/rtk-rewrite.json"
)
if [[ -L "$HOME/.copilot/hooks/secret-scan.json" && "$(readlink "$HOME/.copilot/hooks/secret-scan.json")" == */copilot/hooks/secret-scan.json ]]; then
    rm "$HOME/.copilot/hooks/secret-scan.json"
    print "Removed retired hook link: $HOME/.copilot/hooks/secret-scan.json"
fi
typeset hook_src
for hook_src destination in "${(@kv)agent_hooks}"; do
    if [[ -L "$destination" && "$(readlink "$destination")" == "$hook_src" ]]; then
        print "Hook file already linked: $destination"
        continue
    fi
    mkdir -p "${destination:h}"
    link_file "$hook_src" "$destination"
done

configure_copilot || LINK_FAILURE=1

title "Linking Pi agent extensions"
typeset pi_agent_dir="${PI_CODING_AGENT_DIR:-$HOME/.pi/agent}" pi_settings="$DOTFILES/pi/settings.json" pi_extension pi_merged pi_tmp
mkdir -p "$pi_agent_dir/extensions"
for pi_extension in "$DOTFILES"/pi/extensions/*(N); do
    link_file "$pi_extension" "$pi_agent_dir/extensions/${pi_extension:t}"
done
if ! command -v jq >/dev/null 2>&1; then
    warning "jq not found; skipping Pi settings"
else
    destination="$pi_agent_dir/settings.json"
    [[ -s "$destination" ]] || (umask 077 && print '{}' > "$destination")
    if pi_merged="$(jq -s '.[0] as $l | .[1] as $t
        | ($l * ($t | del(.defaultTools)))
        | if $l | has("defaultTools") then . else .defaultTools = $t.defaultTools end' "$destination" "$pi_settings")"; then
        if [[ "$pi_merged" == "$(<"$destination")" ]]; then
            print "Pi settings already merged: $destination"
        elif pi_tmp="$(mktemp "$destination.XXXXXX")" && chmod 600 "$pi_tmp" \
            && print -r -- "$pi_merged" > "$pi_tmp" && mv -f "$pi_tmp" "$destination"; then
            print "Merged Pi settings into $destination"
        else
            [[ -n "$pi_tmp" ]] && rm -f "$pi_tmp"
            warning "Could not write Pi settings to $destination"
            LINK_FAILURE=1
        fi
    else
        warning "Could not merge Pi settings into $destination"
        LINK_FAILURE=1
    fi
fi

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

title "Adding MCP servers to Copilot and Antigravity"
typeset mcp_src mcp_merged mcp_tmp
typeset -A mcp_configs=(
    "$DOTFILES/copilot/mcp-config.json" "$HOME/.copilot/mcp-config.json"
    "$DOTFILES/antigravity/mcp_config.json" "$HOME/.gemini/config/mcp_config.json"
)
if ! command -v jq >/dev/null 2>&1; then
    warning "jq not found; skipping Copilot and Antigravity MCP servers"
else
    for mcp_src destination in "${(@kv)mcp_configs}"; do
        if [[ -L "$destination" ]]; then
            warning "$destination is a symlink; add the servers from $mcp_src to its source"
            continue
        fi
        mkdir -p "${destination:h}"
        [[ -s "$destination" ]] || (umask 077 && print '{}' > "$destination")
        mcp_tmp=""
        if ! mcp_merged="$(jq -s '.[0] as $l | .[1] as $t | $l | .mcpServers = ($t.mcpServers + ($l.mcpServers // {}))' "$destination" "$mcp_src")"; then
            warning "Could not merge MCP servers into $destination"
            LINK_FAILURE=1
        elif jq -e --argjson merged "$mcp_merged" '. == $merged' "$destination" >/dev/null; then
            print "MCP servers already present: $destination"
        elif mcp_tmp="$(mktemp "$destination.XXXXXX")" && chmod 600 "$mcp_tmp" \
            && print -r -- "$mcp_merged" > "$mcp_tmp" && mv -f "$mcp_tmp" "$destination"; then
            print "Added MCP servers to $destination"
        else
            [[ -n "$mcp_tmp" ]] && rm -f "$mcp_tmp"
            warning "Could not write MCP servers to $destination"
            LINK_FAILURE=1
        fi
    done
fi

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

title "Enabling Codex Vim mode"
if [[ -L "$CODEX_CONFIG" ]]; then
    warning "Set tui.vim_mode_default = true in the source of $CODEX_CONFIG"
elif ! command -v yq >/dev/null; then
    warning "yq is required to set tui.vim_mode_default in $CODEX_CONFIG"
elif [[ "$(yq -p toml -o yaml '.tui.vim_mode_default == true' "$CODEX_CONFIG")" == true ]]; then
    print "Vim mode is already the default in $CODEX_CONFIG"
elif yq -p toml -o toml -i '.tui.vim_mode_default = true' "$CODEX_CONFIG"; then
    print "Enabled Vim mode by default in $CODEX_CONFIG"
else
    warning "Could not set tui.vim_mode_default in $CODEX_CONFIG"
    LINK_FAILURE=1
fi

title "Checking Codex history persistence"
if [[ -L "$CODEX_CONFIG" ]]; then
    warning "Ensure history.persistence is \"save-all\" (or unset) and history.max_bytes is unset in the source of $CODEX_CONFIG"
elif ! command -v yq >/dev/null; then
    warning "yq is required to check history settings in $CODEX_CONFIG"
elif [[ "$(yq -p toml -o yaml '((.history.persistence // "save-all") == "save-all") and (.history.max_bytes == null)' "$CODEX_CONFIG")" == true ]]; then
    print "Codex history persistence is unrestricted in $CODEX_CONFIG"
elif yq -p toml -o toml -i '.history.persistence = "save-all" | del(.history.max_bytes)' "$CODEX_CONFIG"; then
    print "Set history.persistence = \"save-all\" and removed history.max_bytes in $CODEX_CONFIG"
else
    warning "Could not update history settings in $CODEX_CONFIG"
    LINK_FAILURE=1
fi

title "Adding the T3 Code MCP server to Codex"
typeset codex_t3="$(sed -n '/^\[mcp_servers\.t3\]$/,/^$/p' "$DOTFILES/codex/profiles/foundry/config.toml")"
if [[ -L "$CODEX_CONFIG" ]]; then
    warning "Add [mcp_servers.t3] to the source of $CODEX_CONFIG"
elif ! command -v yq >/dev/null; then
    warning "yq is required to add mcp_servers.t3 to $CODEX_CONFIG"
elif [[ "$(yq -p toml -o yaml '.mcp_servers | has("t3")' "$CODEX_CONFIG" 2>/dev/null)" == true ]]; then
    print "Codex already has an MCP server named t3 in $CODEX_CONFIG"
elif { cat "$CODEX_CONFIG"; print -r -- $'\n'"$codex_t3" } | yq -p toml -o yaml '.mcp_servers.t3.url' 2>/dev/null | grep -q '^http' \
    && print -r -- $'\n'"$codex_t3" >> "$CODEX_CONFIG"; then
    print "Added the t3 MCP server to $CODEX_CONFIG"
else
    warning "Could not add mcp_servers.t3 to $CODEX_CONFIG"
    LINK_FAILURE=1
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

in_dotfiles_checkout() {
    [[ "$1" == "$DOTFILES/"* ]] || { [[ -d "${DOTFILES:h}/.bare" ]] && [[ "$1" == "${DOTFILES:h}/"* ]] }
}

title "Releasing stock T3 Code from dotfiles"
typeset t3_userdata="$HOME/.t3/userdata" t3_link t3_target t3_dropin t3_found
typeset -i t3_released=0
for t3_link in "$t3_userdata"/{client-settings,keybindings}.json(N@) "$t3_userdata"/providers/antigravity/*/GEMINI.md(N@); do
    t3_target="$(readlink "$t3_link")"
    [[ "$t3_target" == */config/t3code/* || "$t3_target" == */global/AGENTS.md ]] || continue
    in_dotfiles_checkout "$t3_target" || continue
    if [[ "$t3_target" == */config/t3code/* && -f "$t3_target" ]]; then
        if cp -p "$t3_target" "$t3_link.tmp.$$" && mv -f "$t3_link.tmp.$$" "$t3_link"; then
            print "Replaced $t3_link with a copy of $t3_target"
            t3_released+=1
        else
            rm -f "$t3_link.tmp.$$"
            error "Could not replace $t3_link"
            LINK_FAILURE=1
        fi
    elif rm "$t3_link"; then
        print "Removed $t3_link (-> $t3_target)"
        t3_released+=1
    else
        error "Could not remove $t3_link"
        LINK_FAILURE=1
    fi
done
t3_dropin="$HOME/.config/systemd/user/t3code.service.d/claude-path.conf"
if [[ -f "$t3_dropin" && ! -L "$t3_dropin" && "$(<"$t3_dropin")" == "[Service]"$'\n''Environment="PATH='"$HOME"'/.local/bin:'*'/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/games:/usr/local/games:/snap/bin"' ]]; then
    if rm "$t3_dropin"; then
        rmdir "${t3_dropin:h}" 2>/dev/null
        print "Removed $t3_dropin"
        t3_released+=1
        if command -v systemctl >/dev/null 2>&1 && ! systemctl --user daemon-reload; then
            warning "systemctl --user daemon-reload failed; t3code.service keeps the old PATH until the next reload."
        fi
    else
        error "Could not remove $t3_dropin"
        LINK_FAILURE=1
    fi
fi
if [[ -L "$HOME/.config/t3code" ]]; then
    t3_target="$(readlink "$HOME/.config/t3code")"
    if [[ "$t3_target" == */config/t3code ]] && in_dotfiles_checkout "$t3_target" && rm "$HOME/.config/t3code"; then
        print "Removed $HOME/.config/t3code (-> $t3_target)"
        t3_released+=1
    fi
fi
(( t3_released )) || print "Stock T3 Code has no dotfiles links or drop-ins."
if [[ -f "$t3_userdata/settings.json" ]] && command -v jq >/dev/null 2>&1; then
    t3_found="$(jq -r --arg theme "$(jq -r '.id // empty' "$DOTFILES/config/zerobit/themes/dark-night.json" 2>/dev/null)" '
        [ (.providerInstances // {} | to_entries[]
            | select((.key | startswith("dotfiles-")) or ((.key == "claudeAgent" or .key == "codex") and (.value.config.homePath // "") != ""))
            | "providerInstances.\(.key)"),
          (if $theme != "" and .defaultTheme == $theme then "defaultTheme (\($theme))" else empty end)
        ] | join(", ")' "$t3_userdata/settings.json" 2>/dev/null)"
    [[ -z "$t3_found" ]] || info "Left unchanged in $t3_userdata/settings.json (entries dotfiles set earlier; reset them in T3 Code if unwanted): $t3_found"
fi
for t3_link in "$t3_userdata"/themes/{dark-night,eldritch-tmux-nvim}.json(N) "$t3_userdata"/providers/antigravity/*/antigravity-acp/settings.json(N); do
    info "Left unchanged: $t3_link (published or merged by dotfiles earlier)"
done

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

if [[ -d "$ZEROBIT_HOME_DIR" ]]; then
    title "Configuring Zerobit Code"
    typeset zb_userdata="$ZEROBIT_HOME_DIR/userdata" zb_unit="$HOME/.config/systemd/user/zerobitd.service" zb_dropin zb_dropin_content
    typeset -i zb_rc=0
    mkdir -p "$zb_userdata"
    for file in client-settings.json keybindings.json; do
        link_file "$DOTFILES/config/zerobit/$file" "$zb_userdata/$file"
    done
    if command -v zerobit >/dev/null 2>&1; then
        if ! zerobit theme set "$DOTFILES/config/zerobit/themes/dark-night.json" --base-dir "$ZEROBIT_HOME_DIR"; then
            error "zb theme configuration failed."
            LINK_FAILURE=1
        fi
    else
        warning "Skipping the zb theme; install the zerobit CLI and rerun link."
    fi
    python3 "$DOTFILES/bin/zb-config" providers --dotfiles-root "$DOTFILES" --userdata "$zb_userdata" || zb_rc=$?
    case "$zb_rc" in
        0) ;;
        2) warning "Some zb provider profiles are disabled until provisioned; see the diagnostics above." ;;
        *) error "zb provider configuration failed."; LINK_FAILURE=1 ;;
    esac
    if command -v systemctl >/dev/null 2>&1 && [[ -f "$zb_unit" ]]; then
        zb_dropin="$zb_unit.d/claude-path.conf"
        zb_dropin_content="[Service]
Environment=\"PATH=$HOME/.local/bin:$DOTFILES/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin:/usr/games:/usr/local/games:/snap/bin\""
        if [[ ! -f "$zb_dropin" || "$(<"$zb_dropin")" != "$zb_dropin_content" ]]; then
            mkdir -p "${zb_dropin:h}"
            print -r -- "$zb_dropin_content" > "$zb_dropin"
            if systemctl --user daemon-reload && { ! systemctl --user is-active --quiet zerobitd.service || systemctl --user restart zerobitd.service }; then
                success "Updated the zb service PATH drop-in: $zb_dropin"
            else
                error "Reloading zerobitd.service failed after updating $zb_dropin."
                LINK_FAILURE=1
            fi
        fi
    fi
fi

[[ "$LINK_FAILURE" -eq 0 ]] || { error "Dotfiles linking needs attention; see the diagnostics above."; exit 1 }
success "Linking complete"
exit $(( PROFILES_INCOMPLETE ? 2 : 0 ))
