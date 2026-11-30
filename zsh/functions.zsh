####################
# functions
####################

function wt-pull-all() {
    emulate -L zsh
    setopt pipe_fail

    local dry_run=0 arg
    for arg in "$@"; do
        case "$arg" in
            -n|--dry-run) dry_run=1 ;;
            -h|--help)
                print "usage: wt-pull-all [--dry-run]"
                print "Fetch all remotes, add a worktree for every unmerged non-Dependabot remote branch, fast-forward every worktree,"
                print "verify the default branch matches its upstream, then prune worktrees already merged into it."
                return 0
                ;;
            *)
                print -u2 "wt-pull-all: unknown option: $arg"
                return 2
                ;;
        esac
    done

    if ! command -v wt &> /dev/null; then
        print -u2 "wt-pull-all: wt is not installed"
        return 127
    fi
    if ! git rev-parse --git-dir &> /dev/null; then
        print -u2 "wt-pull-all: not inside a git repository"
        return 1
    fi

    local remote
    remote="$(git config --get checkout.defaultRemote)"
    remote="${remote:-origin}"
    if ! git remote get-url "$remote" &> /dev/null; then
        print -u2 "wt-pull-all: remote '$remote' is not configured"
        return 1
    fi

    print "==> Fetching all remotes"
    git fetch --all --prune || return 1

    local default_branch
    default_branch="$(git symbolic-ref --short "refs/remotes/$remote/HEAD" 2> /dev/null)"
    if [[ -z "$default_branch" ]]; then
        git remote set-head "$remote" --auto &> /dev/null
        default_branch="$(git symbolic-ref --short "refs/remotes/$remote/HEAD" 2> /dev/null)"
    fi
    default_branch="${default_branch#"$remote"/}"
    if [[ -z "$default_branch" ]]; then
        print -u2 "wt-pull-all: cannot determine the default branch of '$remote'"
        return 1
    fi

    local -a failures worktree_branches remote_branches
    worktree_branches=(${(f)"$(git worktree list --porcelain | awk '/^branch /{sub("refs/heads/", "", $2); print $2}')"})
    remote_branches=(${(f)"$(git for-each-ref --format='%(refname:strip=3)' "refs/remotes/$remote/" | grep -vx HEAD)"})

    print "==> Adding worktrees for remote branches"
    local branch added=0
    for branch in "${remote_branches[@]}"; do
        if [[ "$branch" == "$default_branch" ]] || (( ${worktree_branches[(Ie)$branch]} )); then
            continue
        fi
        if [[ "$branch" == -* ]]; then
            print "    skipping $branch: name starts with a dash"
            continue
        fi
        if [[ "$branch" == dependabot/* ]]; then
            print "    skipping $branch: Dependabot branch"
            continue
        fi
        if git merge-base --is-ancestor "$remote/$branch" "$remote/$default_branch" 2> /dev/null; then
            print "    skipping $branch: already merged into $default_branch"
            continue
        fi
        if (( dry_run )); then
            print "    would add worktree for $branch"
            continue
        fi
        if wt switch --no-cd --no-hooks "$branch"; then
            (( added++ ))
        else
            failures+=("add worktree for $branch")
        fi
    done
    (( dry_run )) || print "    added $added worktree(s)"

    print "==> Pulling every worktree"
    if (( dry_run )); then
        print "    would run git pull --ff-only in each worktree with an upstream"
    elif ! wt step for-each -- sh -c 'git rev-parse --verify -q @{u} > /dev/null || { echo "Skipping: no upstream"; exit 0; }; git pull --ff-only --no-autostash'; then
        failures+=("pull one or more worktrees")
    fi

    print "==> Checking $default_branch against $remote/$default_branch"
    local main_path ahead behind main_ok=1
    main_path="$(git worktree list --porcelain | awk -v ref="refs/heads/$default_branch" '/^worktree /{path=$2} $0 == "branch " ref {print path}')"
    if ! git show-ref --verify -q "refs/heads/$default_branch"; then
        if (( dry_run )); then
            print "    would create local $default_branch tracking $remote/$default_branch"
        else
            git branch --track "$default_branch" "$remote/$default_branch" > /dev/null
        fi
    fi
    if [[ -z "$main_path" ]] && (( ! dry_run )) && git show-ref --verify -q "refs/heads/$default_branch"; then
        git fetch "$remote" "$default_branch:$default_branch" 2> /dev/null
    fi
    read -r ahead behind <<< "$(git rev-list --left-right --count "$default_branch...$remote/$default_branch" 2> /dev/null)"
    if [[ -z "$ahead" ]]; then
        print -u2 "    $default_branch is not available locally"
        main_ok=0
    elif (( behind > 0 )); then
        print -u2 "    $default_branch is behind $remote/$default_branch by $behind commit(s)$( (( ahead > 0 )) && print -n " and ahead by $ahead; the branches have diverged")"
        [[ -n "$main_path" ]] && print -u2 "    resolve in $main_path (uncommitted changes or a non-fast-forward history block the update)"
        main_ok=0
    elif (( ahead > 0 )); then
        print "    $default_branch has all remote changes but is ahead by $ahead unpushed commit(s)"
    else
        print "    $default_branch is up to date with $remote/$default_branch at $(git rev-parse --short "$default_branch")"
    fi
    (( main_ok )) || failures+=("$default_branch is not up to date")

    print "==> Pruning worktrees merged into $default_branch"
    if (( dry_run )); then
        wt step prune --dry-run || failures+=("prune dry run")
    else
        wt step prune --foreground || failures+=("prune merged worktrees")
    fi

    if (( ${#failures} )); then
        print -u2 "==> wt-pull-all finished with problems:"
        local failure
        for failure in "${failures[@]}"; do
            print -u2 "    - $failure"
        done
        return 1
    fi
    print "==> Done"
}


function daily() {
    local date="${1:-$(date +%Y-%m-%d)}"
    local note="$HOME/notes/SecondBrain/0.Quick Notes 📨/Daily Stuff/${date}.md"
    tmux new-window -n "${date}" "nvim '${note}'" 2>/dev/null || nvim "$note"
}

# print available colors and their numbers
function colours() {
    for i in {0..255}; do
        printf "\x1b[38;5;${i}m colour${i}"
        if (( $i % 5 == 0 )); then
            printf "\n"
        else
            printf "\t"
        fi
    done
}

function ghmerge(){
gh pr view "$1" --json state -q '.state' -q '.state' | grep -q "OPEN" && gh pr diff "$1" && printf "Approve and merge PR #$1? [y/N] " && read ans && { [[ $ans =~ ^[Yy]$ ]] && gh pr review "$1" --approve && gh pr merge "$1" --rebase || echo "Canceled."; }
}

function ts(){
  sesh connect "$(sesh list -i | gum filter --limit 1 --placeholder 'Pick a sesh' --prompt='⚡')"
}

function sesh-sessions() {
  {
    exec </dev/tty
    exec <&1
    local session
    session=$(sesh list -t -c | fzf --height 40% --reverse --border-label ' sesh ' --border --prompt '⚡  ')
    zle reset-prompt > /dev/null 2>&1 || true
    [[ -z "$session" ]] && return
    sesh connect $session
  }
}

zle     -N             sesh-sessions
bindkey -M emacs '\es' sesh-sessions
bindkey -M vicmd '\es' sesh-sessions
bindkey -M viins '\es' sesh-sessions

function cx() { cd "$@" && l; }
# Create a new directory and enter it
function md() {
    mkdir -p "$@" && cd "$@"
}

function db() {
    DOCKERFILE="${1:-.}"
    IMAGENAME="${2:-tempname}"
    PATTOKEN="${3:-$PAT}"

    echo "Building $DOCKERFILE with $IMAGENAME"

    PAT_SECRET="$PATTOKEN" DOCKER_BUILDKIT=1 docker build -f "$DOCKERFILE" -t "$IMAGENAME:tempbuild$RANDOM" --secret id=PAT,env=PAT_SECRET .
}

function clitools(){
if [[ -d $CODE_DIR/clitools ]]; then
     cd $CODE_DIR/clitools
else
gh repo clone hacker1db/clitools $CODE_DIR/clitools
fi

}

# Create a new secure code review worktree
# Usage: newreview <name> [-i <issue-number>] [-p]
function newreview(){
  if [[ ! -d $CODE_DIR/clitools ]]; then
    echo "clitools not found. Cloning..."
    gh repo clone hacker1db/clitools $CODE_DIR/clitools
  fi
  $CODE_DIR/clitools/new-secure-review.sh "$@"
}

help() {
    "$@" --help 2>&1 | bathelp
}

function bd() {
    git diff --name-only --relative --diff-filter=d -z | xargs -0 bat --diff --
}


function hist() {
    history | awk '{a[$2]++}END{for(i in a){print a[i] " " i}}' | sort -rn | head
}

# find shorthand
function f() {
    find . -name "$1"
}


# Start an HTTP server from a directory, optionally specifying the port
function server() {
    # local port="${1:-8000}"
    # open "http://localhost:${port}/"
    # Set the default Content-Type to `text/plain` instead of `application/octet-stream`
    # And serve everything as UTF-8 (although not technically correct, this doesn’t break anything for binary files)
    # python3 -c $'import SimpleHTTPServer;\nmap = SimpleHTTPServer.SimpleHTTPRequestHandler.extensions_map;\nmap[""] = "text/plain";\nfor key, value in map.items():\n\tmap[key] = value + ";charset=UTF-8";\nSimpleHTTPServer.test();' "$port"
    python3 -m http.server
}


# take this repo and copy it to somewhere else minus the .git stuff.
function gitexport(){
    mkdir -p "$1"
    git archive master | tar -x -C "$1"
}

# get gzipped size
function gz() {
    echo "orig size    (bytes): "
    cat "$1" | wc -c
    echo "gzipped size (bytes): "
    gzip -c "$1" | wc -c
}

# All the dig info
function digga() {
    dig +nocmd "$1" any +multiline +noall +answer
}

# Escape UTF-8 characters into their 3-byte format
function escape() {
    printf "\\\x%s" $(printf "$@" | xxd -p -c1 -u)
    echo # newline
}

# Decode \x{ABCD}-style Unicode escape sequences
function unidecode() {
    perl -CO -e '$_ = join(" ", @ARGV); s/\\x\{([0-9A-Fa-f]+)\}/chr(hex($1))/ge; print' -- "$@"
    echo # newline
}

# Extract archives - use: extract <file>
# Credits to http://dotfiles.org/~pseup/.bashrc
function extract() {
    if [ -f $1 ] ; then
        case $1 in
            *.tar.bz2) tar xjf $1 ;;
            *.tar.gz) tar xzf $1 ;;
            *.bz2) bunzip2 $1 ;;
            *.rar) rar x $1 ;;
            *.gz) gunzip $1 ;;
            *.tar) tar xf $1 ;;
            *.tbz2) tar xjf $1 ;;
            *.tgz) tar xzf $1 ;;
            *.zip) unzip $1 ;;
            *.Z) uncompress $1 ;;
            *.7z) 7z x $1 ;;
            *) echo "'$1' cannot be extracted via extract()" ;;
        esac
    else
        echo "'$1' is not a valid file"
    fi
}

# syntax highlight the contents of a file or the clipboard and place the result on the clipboard
function hl() {
    if [ -z "$3" ]; then
        src=$( pbpaste )
    else
        src=$( cat $3 )
    fi

    if [ -z "$2" ]; then
        style="moria"
    else
        style="$2"
    fi

    echo $src | highlight -O rtf --syntax $1 --font Inconsoloata --style $style --line-number --font-size 24 | pbcopy
}


function set-ns() {
kubectl config set-context --current --namespace="$@"
}

function mds(){
    glow -p "$@" -s dark | less -r
}

function cytj(){
    yq -Poy "$@"
}

function azdlogin(){
        if [ -z "$1" ]; then
            echo "Usage: dlogin <registry>"
            return 1
       fi
    az acr login -n "$@" --expose-token --query 'accessToken' -o tsv | podman login -u 00000000-0000-0000-0000-000000000000 --password-stdin "$@.azurecr.io"
}
# Add an issue/PR URL to a GitHub project; GHA_OWNER and GHA_PROJECT are set in the private ~/.localrc.
function gha(){
       gh project item-add "${GHA_PROJECT:?set GHA_PROJECT in ~/.localrc}" --owner "${GHA_OWNER:?set GHA_OWNER in ~/.localrc}" --url "$@"
}
function brew-cleanup(){
    local brewfile="${DOTFILES:-$HOME/Developer/dotfiles/main}/install/brewfile"
    local snapshot
    local leaves
    local formula
    local -a missing_formulae

    if [[ ! -f "$brewfile" ]]; then
        echo "Brewfile not found: $brewfile"
        return 1
    fi

    snapshot="$(mktemp "${TMPDIR:-/tmp}/brewfile.XXXXXX")" || return 1
    command brew bundle dump --mas --tap --cask --brews --file="$snapshot" --force || {
        rm -f "$snapshot"
        return 1
    }

    leaves="$(command brew leaves)" || {
        rm -f "$snapshot"
        return 1
    }

    for formula in ${(f)leaves}; do
        if ! awk -v target="$formula" '
            /^brew "/ {
                name = $0
                sub(/^brew "/, "", name)
                sub(/".*/, "", name)
                count = split(name, parts, "/")
                if (name == target || (index(target, "/") == 0 && parts[count] == target)) found = 1
            }
            END { exit(found ? 0 : 1) }
        ' "$snapshot"; then
            missing_formulae+=("$formula")
        fi
    done

    if (( ${#missing_formulae[@]} )); then
        echo "Brewfile was not updated; the dump omitted installed formulae: ${missing_formulae[*]}"
        rm -f "$snapshot"
        return 1
    fi

    local merged
    merged="$(mktemp "${TMPDIR:-/tmp}/brewfile-merged.XXXXXX")" || { rm -f "$snapshot"; return 1 }
    awk -v platform="$OSTYPE" '
        function package(line, kind, name) {
            kind = line; sub(/ .*/, "", kind)
            name = line; sub(/^[^"]*"/, "", name); sub(/".*/, "", name)
            return kind " " tolower(name)
        }
        FILENAME == ARGV[1] {
            if ($0 ~ /^(tap|brew|cask|mas) "/ && $0 ~ /OS[.](mac|linux)[?]/) {
                key = package($0)
                guarded[key] = $0
                order[++count] = key
            }
            next
        }
        /^(tap|brew|cask|mas) "/ {
            key = package($0)
            seen[key] = 1
            if (key in guarded) { print guarded[key]; next }
        }
        { print }
        END {
            for (i = 1; i <= count; i++) {
                key = order[i]
                if (seen[key]) continue
                if ((platform !~ /^darwin/ && guarded[key] ~ / if OS[.]mac[?]$/) ||
                    (platform !~ /^linux/ && guarded[key] ~ / if OS[.]linux[?]$/)) print guarded[key]
            }
        }
    ' "$brewfile" "$snapshot" > "$merged" || { rm -f "$snapshot" "$merged"; return 1 }
    mv "$merged" "$brewfile" || { rm -f "$snapshot" "$merged"; return 1 }
    rm -f "$snapshot"
    command brew cleanup || return 1
    command brew doctor
}

function update-node-tools(){
    if ! command -v pnpm >/dev/null 2>&1; then
        echo "pnpm not found."
        return 1
    fi

    local default_home="$HOME/.local/share/pnpm"
    [[ "$OSTYPE" != darwin* ]] || default_home="$HOME/Library/pnpm"
    local -x PNPM_HOME="${PNPM_HOME:-$default_home}"
    local -x PATH="$PATH:$PNPM_HOME/bin:$PNPM_HOME"
    local packages
    mkdir -p "$PNPM_HOME" || return 1
    packages="$(pnpm list --global --depth -1)" || return 1

    local -a unmanaged=("@openai/codex-security")
    local package removed=0
    for package in $unmanaged; do
        if print -r -- "$packages" | grep -qF -- "── ${package}@"; then
            echo "Removing $package from global pnpm (not updatable from the registry)..."
            pnpm remove --global "$package" || return 1
            removed=1
        fi
    done
    if (( removed )); then
        packages="$(pnpm list --global --depth -1)" || return 1
    fi

    if ! print -r -- "$packages" | grep -Eq '^[├└]── '; then
        echo "No global pnpm packages found."
        if command -v npm >/dev/null 2>&1; then
            local npm_global_count
            npm_global_count="$(npm list -g --depth=0 2>/dev/null | grep -Ec '^[├└]── ' || true)"
            if [[ "${npm_global_count:-0}" -gt 0 ]]; then
                echo "Found ${npm_global_count} npm global package(s). Run: npm update -g"
            fi
        fi
        return 0
    fi

    echo "Updating global pnpm packages..."
    if ! pnpm update --global --latest; then
        echo "Global pnpm update failed."
        return 1
    fi
    echo "All global pnpm packages updated!"
}

function get-azsubcount(){

    count=$(az account list --all | jq '.[].name' | wc | awk '{print $1}')
    echo "You have $count Azure subscriptions"
}
## Set DOCKER_HOST to point to Podman socket
function docker_set_host_to_podman_socket()
{
    local socket_path="$(podman machine inspect --format '{{.ConnectionInfo.PodmanSocket.Path}}')"
    local unix_domain_socket="unix://$socket_path"
    echo "Setting DOCKER_HOST=$unix_domain_socket"
    export DOCKER_HOST="$unix_domain_socket"
}

function drawio-open() {
    local root="${1:-$(git rev-parse --show-toplevel 2>/dev/null || pwd)}"
    local -a files
    files=("${(@f)$(find "$root" \( -name "*.drawio.png" -o -name "*.drawio" \) 2>/dev/null)}")
    (( ${#files} )) || { echo "No draw.io diagrams found in $root"; return 1; }
    open -a draw.io "${files[@]}"
}

# Scaffold BMAD-METHOD into the current project (Claude Code + Codex).
# Extra args pass through, e.g. `bmad-init --directory .`.
# Set GITHUB_TOKEN first to avoid the 60/hr anonymous GitHub API rate limit
# when the external modules (bmb, cis) resolve their release tags.
function bmad-init() {
  bmad-method install --yes \
    --modules bmm,bmb,cis \
    --tools claude-code,codex "$@"
}

# Caido: local instance in the background (proxy :8082 invisible, UI :8081), or a remote one.
# `caido [--local|--remote [URL]|--url URL] [start|stop|status|logs|fg|url|proxy]`
# Remote URL: argument, else $CAIDO_REMOTE_URL (set in ~/.localrc). Proxy: $CAIDO_REMOTE_PROXY,
# else the remote host on $CAIDO_PROXY_PORT. Default mode: $CAIDO_MODE, else local.
# Pair with `caido-thick up <domain>` for thick clients (local mode).
function caido() {
  local mode="${CAIDO_MODE:-local}" remote="${CAIDO_REMOTE_URL:-}"
  while (( $# )); do
    case "$1" in
      --local)  mode=local; shift ;;
      --remote) mode=remote; shift
                if [[ ${1:-} == http(|s)://* ]]; then remote="$1"; shift; fi ;;
      --url)    [[ -n ${2:-} ]] || { echo "caido: --url needs a URL" >&2; return 1; }
                mode=remote; remote="$2"; shift 2 ;;
      *)        break ;;
    esac
  done

  if [[ $mode == remote ]]; then
    [[ -n $remote ]] || { echo "caido: no remote URL; pass --remote <url> or set CAIDO_REMOTE_URL" >&2; return 1; }
    [[ $remote == *://* ]] || remote="https://$remote"
    [[ $remote == http(|s)://* ]] || { echo "caido: remote URL must be http(s)://" >&2; return 1; }
    remote="${remote%/}"
    local authority="${${remote#*://}%%/*}" host
    [[ $authority == *@* ]] && { echo "caido: remote URL must not contain credentials" >&2; return 1; }
    if [[ $authority == \[* ]]; then
      host="${authority%%\]*}]"
    else
      host="${authority%%:*}"
    fi
    local proxy="${CAIDO_REMOTE_PROXY:-http://$host:${CAIDO_PROXY_PORT:-8082}}"
    case "${1:-start}" in
      start|status)
        if curl -fsS --max-time 5 -o /dev/null --url "$remote/health"; then
          echo "Remote Caido up → UI $remote  proxy $proxy"
        else
          echo "Remote Caido unreachable at $remote/health" >&2; return 1
        fi ;;
      url)   echo "$remote" ;;
      proxy) echo "$proxy" ;;
      stop|logs|fg) echo "caido: '$1' is managed on the remote server" >&2; return 1 ;;
      *)     echo "usage: caido --remote [URL] [start|status|url|proxy]" >&2; return 1 ;;
    esac
    return
  fi

  local dir="${XDG_CACHE_HOME:-$HOME/.cache}/caido"
  local pidfile="$dir/caido.pid" log="$dir/caido.log"
  local -a args=(--proxy-listen "127.0.0.1:${CAIDO_PROXY_PORT:-8082}"
                 --ui-listen "127.0.0.1:${CAIDO_UI_PORT:-8081}" --invisible)
  local pid="$(cat "$pidfile" 2>/dev/null)"
  local running=false
  [[ -n $pid ]] && kill -0 "$pid" 2>/dev/null && running=true
  mkdir -p "$dir"

  case "${1:-start}" in
    start)
      if $running; then
        echo "Caido already running (pid $pid) → http://127.0.0.1:${CAIDO_UI_PORT:-8081}"
        return 0
      fi
      local holder="$(lsof -nP -iTCP:${CAIDO_PROXY_PORT:-8082} -sTCP:LISTEN -t 2>/dev/null | head -1)"
      if [[ -n $holder ]]; then
        echo "Port ${CAIDO_PROXY_PORT:-8082} already in use by pid $holder ($(ps -o comm= -p $holder)). Stop it first." >&2
        return 1
      fi
      nohup caido-cli "${args[@]}" "${@:2}" >>"$log" 2>&1 &!
      echo $! >"$pidfile"
      sleep 1
      if kill -0 "$(cat "$pidfile")" 2>/dev/null; then
        echo "Caido started (pid $(cat "$pidfile")) → http://127.0.0.1:${CAIDO_UI_PORT:-8081}  logs: caido logs"
      else
        echo "Caido failed to start; last log lines:" >&2; tail -20 "$log" >&2; return 1
      fi ;;
    stop)
      $running || { echo "Caido not running"; rm -f "$pidfile"; return 0; }
      kill "$pid" && rm -f "$pidfile" && echo "Caido stopped (pid $pid)" ;;
    status)
      $running && echo "running (pid $pid)" || { echo "not running"; return 1; } ;;
    logs)  tail -f "$log" ;;
    fg)    $running && { echo "Caido already running in background (pid $pid); 'caido stop' first" >&2; return 1; }
           caido-cli "${args[@]}" "${@:2}" ;;
    url)   echo "http://127.0.0.1:${CAIDO_UI_PORT:-8081}" ;;
    proxy) echo "http://127.0.0.1:${CAIDO_PROXY_PORT:-8082}" ;;
    *)     echo "usage: caido [--local|--remote [URL]|--url URL] [start|stop|status|logs|fg|url|proxy] [extra caido-cli flags]" >&2; return 1 ;;
  esac
}
