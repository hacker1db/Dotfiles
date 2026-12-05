#!/usr/bin/env zsh
export DOTFILES="${${(%):-%x}:A:h:h}"
path=("$DOTFILES/bin" ${path:#$DOTFILES/bin})
export PATH

title() { print "\n\e[1;35m$1\e[0m\n\e[1;38;5;243m==============================\e[0m" }
info() { print "\e[1;34mInfo:\e[0m $1" }
warning() { print "\e[1;33mWarning:\e[0m $1" }
error() { print "\e[1;31mError:\e[0m $1" }
success() { print "\e[1;32m$1\e[0m" }

load_brew_env() {
    command -v brew >/dev/null 2>&1 && return 0
    local candidate
    for candidate in /opt/homebrew/bin/brew /usr/local/bin/brew /home/linuxbrew/.linuxbrew/bin/brew; do
        [[ -x "$candidate" ]] && eval "$("$candidate" shellenv)" && return 0
    done
    return 1
}

zerobit_home() {
    if [[ -n "${ZEROBIT_HOME:-}" ]]; then
        print -r -- "${ZEROBIT_HOME/#\~/$HOME}"
    elif [[ "$OSTYPE" == darwin* ]]; then
        print -r -- "$HOME/Library/Application Support/Zerobit Code"
    elif [[ "${XDG_DATA_HOME:-}" == /* ]]; then
        print -r -- "$XDG_DATA_HOME/zerobit-code"
    else
        print -r -- "$HOME/.local/share/zerobit-code"
    fi
}

deferred_installs_file() { print "${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/deferred-installs" }

link_file() {
    local src="$1" dest="$2"
    if [[ -L "$dest" && "$(readlink "$dest")" == "$src" ]]; then
        return 0
    elif [[ -L "$dest" || ! -e "$dest" ]]; then
        ln -sfn "$src" "$dest"
        print "Linked $dest -> $src"
    elif [[ -d "$dest" && -z "$(print -l -- "$dest"/*(DN[1]))" ]]; then
        rmdir "$dest" && ln -sfn "$src" "$dest"
        print "Replaced empty $dest with link -> $src"
    elif [[ -f "$dest" && -f "$src" ]] && cmp -s "$src" "$dest"; then
        ln -sfn "$src" "$dest.link.$$" && mv -f "$dest.link.$$" "$dest"
        print "Replaced $dest (same content) with link -> $src"
    else
        warning "Left $dest in place: it differs from $src. To use the dotfiles version, run: rm ${(qq)dest} && ${(qq)DOTFILES}/install.sh link"
        return 1
    fi
}

find_github_checkout() {
    local slug="${(L)1}" dir url
    for dir in "$HOME/Developer/${slug#*/}" "$HOME"/Developer/*/"${slug#*/}"(N); do
        [[ -d "$dir" ]] || continue
        url="$(git -C "$dir" config --get remote.origin.url 2>/dev/null)" || continue
        [[ "${(L)url}" =~ "^(git@github\.com:|ssh://git@github\.com/|https://github\.com/|git@github-[a-z0-9._-]+:)${slug//./\\.}(\.git)?\$" ]] && { print "$dir"; return 0 }
    done
    return 1
}

github_ssh_preflight() {
    if [[ -n "${GITHUB_SSH_OK:-}" ]]; then
        [[ "$GITHUB_SSH_OK" == 1 ]]; return
    fi
    local output known="$HOME/.ssh/known_hosts"
    if ! ssh-keygen -F github.com -f "$known" &> /dev/null; then
        mkdir -p "$HOME/.ssh" && chmod 700 "$HOME/.ssh"
        print -l \
            "github.com ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOMqqnkVzrm0SdG6UOoqKLsabgH5C9okWi0dh2l9GKJl" \
            "github.com ecdsa-sha2-nistp256 AAAAE2VjZHNhLXNoYTItbmlzdHAyNTYAAAAIbmlzdHAyNTYAAABBBEmKSENjQEezOmxkZMy7opKgwFB9nkt5YRrYMjNuG5N87uRgg6CLrbo5wAdT/y6v0mKV0U2w0WZ2YB/++Tpockg=" \
            "github.com ssh-rsa AAAAB3NzaC1yc2EAAAADAQABAAABgQCj7ndNxQowgcQnjshcLrqPEiiphnt+VTTvDP6mHBL9j1aNUkY4Ue1gvwnGLVlOhGeYrnZaMgRK6+PKCUXaDbC7qtbW8gIkhL7aGCsOr/C56SJMy/BCZfxd1nWzAOxSDPgVsmerOBYfNqltV9/hWCqBywINIR+5dIg6JTJ72pcEpEjcYgXkE2YEFXV1JHnsKgbLWNlhScqb2UmyRkQyytRLtL+38TGxkxCflmO+5Z8CSSNY7GidjMIZ7Q4zMjA2n1nGrlTDkzwDCsw+wqFPGQA179cnfGWOWRVruj16z6XyvxvjJwbz0wQZ75XK5tKSb7FNyeIEs4TT4jk+S4dhPeAUC5y+bDYirYgM4GC7uEnztnZyaVWQ7B381AK4Qdrwt51ZqExKbQpTUNn+EjqoTwvqNj4kqx5QUCI0ThS/YkOxJCXmPUWZbhjpCg56i+2aB6CmK2JGhn57K5mj0MNdBXA4/WnwH6XoPWJzK5Nyu2zB3nAZp+S5hpQs+p1vN1/wsjk=" \
            >> "$known"
    fi
    output="$(ssh -T -o BatchMode=yes -o ConnectTimeout=10 -o StrictHostKeyChecking=yes git@github.com 2>&1 || true)"
    if [[ "$output" == *"successfully authenticated"* ]]; then
        export GITHUB_SSH_OK=1
        return 0
    fi
    export GITHUB_SSH_OK=0
    warning "GitHub SSH authentication is not available; GitHub clones will use HTTPS (gh supplies credentials when logged in)."
    print -u2 "  ssh said: $(print -r -- "$output" | tail -n 1)"
    return 1
}

run_installer() {
    local url="$1" shell="$2" script rc
    script="$(mktemp)" || return 1
    if ! curl --proto "=https" --tlsv1.2 -fsSL "$url" -o "$script"; then
        rm -f "$script"
        return 1
    fi
    "$shell" "$script"
    rc=$?
    rm -f "$script"
    return $rc
}

pinned_clone() {
    local url="$1" dest="$2" rev="$3"
    git clone --quiet "$url" "$dest" || return 1
    git -C "$dest" -c advice.detachedHead=false checkout --quiet "$rev" || { rm -rf "$dest"; return 1 }
}

github_repo_url() {
    github_ssh_preflight >&2 && print "git@github.com:$1.git" || print "https://github.com/$1.git"
}

github_git() {
    export GIT_TERMINAL_PROMPT=0
    if ! command -v gh >/dev/null 2>&1 || ! gh auth status >/dev/null 2>&1; then
        git "$@"
    elif github_ssh_preflight >/dev/null 2>&1; then
        git -c credential.helper= -c 'credential.helper=!gh auth git-credential' "$@"
    else
        git -c credential.helper= -c 'credential.helper=!gh auth git-credential' \
            -c url.https://github.com/.insteadOf=git@github.com: "$@"
    fi
}

github_repo_accessible() { github_git ls-remote --exit-code "$1" HEAD >/dev/null 2>&1 }

github_clone() { github_git clone "$@" }

github_owner() {
    if [[ -n "${DOTFILES_GITHUB_OWNER:-}" ]]; then
        print "$DOTFILES_GITHUB_OWNER"
        return
    fi
    local owner
    owner="$(git config --get github.user 2>/dev/null)"
    [[ -n "$owner" ]] && { print "$owner"; return }
    owner="$(git -C "$DOTFILES" remote get-url origin 2>/dev/null |
        sed -nE 's#^(git@github\.com:|ssh://git@github\.com/|https?://github\.com/)([^/]+)/.*#\2#p')"
    [[ -n "$owner" ]] || return 1
    print "$owner"
}

clitools_dir() {
    local owner found
    if [[ -n "${CLITOOLS_DIR:-}" ]]; then
        print "$CLITOOLS_DIR"
    elif owner="$(github_owner 2>/dev/null)" && found="$(find_github_checkout "$owner/clitools")"; then
        [[ -d "$found/.bare" ]] && print "$found/main" || print "$found"
    else
        print "$HOME/Developer/clitools/main"
    fi
}

update_clean_checkout() {
    local dir="$1" url slug
    url="$(git -C "$dir" config --get remote.origin.url 2>/dev/null)"
    slug="$(print -r -- "$url" | sed -nE 's#^(ssh://)?(git@)?github-[^:/]+[:/](.+)$#\3#p')"
    if [[ -n "$slug" ]]; then
        git -C "$dir" remote set-url origin "git@github.com:${slug%.git}.git"
        print "Rewrote ${dir:t} origin $url -> git@github.com:${slug%.git}.git"
    fi
    if [[ -n "$(git -C "$dir" status --porcelain --untracked-files=normal 2>/dev/null)" ]]; then
        warning "$dir has local changes; preserving it without fetching or updating."
    else
        github_git -C "$dir" fetch --quiet && git -C "$dir" merge --ff-only --quiet '@{u}' 2>/dev/null ||
            print "Could not update ${dir:t}; using existing copy"
    fi
}

op_agent_first_key() {
    [[ -f "$1" ]] || return 0
    awk '
        /^[[:space:]]*\[\[ssh-keys\]\][[:space:]]*$/ { if (seen++) exit; next }
        seen && /^[[:space:]]*(item|vault)[[:space:]]*=/ {
            key = $0; sub(/^[[:space:]]*/, "", key); sub(/[[:space:]]*=.*/, "", key)
            v = $0; sub(/^[^"]*"/, "", v); sub(/"[[:space:]]*$/, "", v); val[key] = v
        }
        END { print val["item"]; print val["vault"] }
    ' "$1"
}

op_agent_put_first() {
    local file="$1" tmp="$1.tmp"
    mkdir -p "${file:h}" && chmod 700 "${file:h}" || return 1
    [[ -f "$file" ]] || : > "$file"
    OP_ITEM="$2" OP_VAULT="$3" awk '
        function value(line) { sub(/^[^"]*"/, "", line); sub(/"[[:space:]]*$/, "", line); return line }
        function flush() {
            if (!open) return
            sub(/\n+$/, "", block)
            if (item == ENVIRON["OP_ITEM"] && vault == ENVIRON["OP_VAULT"]) { if (first == "") first = block }
            else rest = rest "\n\n" block
            open = 0; block = item = vault = ""
        }
        /^[[:space:]]*\[\[ssh-keys\]\][[:space:]]*$/ { flush(); open = 1; block = "[[ssh-keys]]"; next }
        !open { pre = pre $0 "\n"; next }
        {
            block = block "\n" $0
            if ($0 ~ /^[[:space:]]*item[[:space:]]*=/) item = value($0)
            if ($0 ~ /^[[:space:]]*vault[[:space:]]*=/) vault = value($0)
        }
        END {
            flush()
            if (first == "") first = "[[ssh-keys]]\nitem = \"" ENVIRON["OP_ITEM"] "\"\nvault = \"" ENVIRON["OP_VAULT"] "\""
            sub(/^\n+/, "", pre); sub(/\n+$/, "", pre)
            printf "%s%s%s\n", (pre == "" ? "" : pre "\n\n"), first, rest
        }
    ' "$file" > "$tmp" && chmod 600 "$tmp" && mv -f "$tmp" "$file"
}

use_pnpm_path() {
    local default_home="$HOME/.local/share/pnpm"
    [[ "$OSTYPE" != darwin* ]] || default_home="$HOME/Library/pnpm"
    export PNPM_HOME="${PNPM_HOME:-$default_home}"
    [[ ":$PATH:" == *":$PNPM_HOME/bin:"* ]] || export PATH="$PNPM_HOME/bin:$PNPM_HOME:$PATH"
    rehash
}

ensure_pnpm() {
    use_pnpm_path
    [[ -x "$PNPM_HOME/bin/pnpm" ]] && return 0
    info "Installing pnpm to $PNPM_HOME"
    PNPM_HOME="$PNPM_HOME" PNPM_NO_MODIFY_PATH=1 run_installer https://get.pnpm.io/install.sh sh || return 1
    rehash
    [[ -x "$PNPM_HOME/bin/pnpm" ]]
}

# --assisted-approval only works with -p, so interactive sessions get Assisted
# permissions from this setting instead. ~/.copilot/settings.json also holds
# machine-local state, so set the one key rather than linking the file.
configure_copilot() {
    title "Configuring Copilot CLI"
    use_pnpm_path
    if (( ! $+commands[copilot] )); then
        print "Copilot CLI not installed; skipping"
    elif copilot config --list 2>/dev/null | grep -qx 'defaultPermissionMode=assisted'; then
        print "Copilot default permission mode already assisted"
    elif copilot config defaultPermissionMode assisted >/dev/null; then
        print "Set Copilot default permission mode to assisted"
    else
        warning "Could not set Copilot default permission mode"
        return 1
    fi
}
