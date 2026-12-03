zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'

zstyle ':completion:*' insert-tab pending

zstyle ':completion:*' completer _expand _complete _files _correct _approximate

zstyle ':completion:*:git-checkout:*' sort false
zstyle ':completion:*:descriptions' format '[%d]'
zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
zstyle ':completion:*' menu no
zstyle ':fzf-tab:complete:cd:*' fzf-preview 'eza -1 --color=always $realpath'
zstyle ':fzf-tab:*' switch-group '<' '>'


if command -v sesh &> /dev/null; then
    cached_init sesh-completion sesh sesh completion zsh && source "$REPLY"
fi

if command -v skillctl &> /dev/null; then
    cached_init skillctl-completion skillctl skillctl completion zsh && source "$REPLY"
fi

if command -v t3 &> /dev/null; then
    _t3_cache="${XDG_CACHE_HOME:-$HOME/.cache}/zsh/_t3_completion.zsh"
    _t3_bin="${T3CODE_HOME:-$HOME/.t3}/runtime/versions"
    if [[ ! -s $_t3_cache || $_t3_bin -nt $_t3_cache ]]; then
        mkdir -p "${_t3_cache:h}"
        t3 --completions zsh > "$_t3_cache" 2>/dev/null || rm -f "$_t3_cache"
    fi
    [[ -s $_t3_cache ]] && source "$_t3_cache"
    unset _t3_cache _t3_bin
fi

if [[ -n $HOMEBREW_PREFIX && -r "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh" ]]; then
    ZSH_AUTOSUGGEST_MANUAL_REBIND=1
    ZSH_AUTOSUGGEST_BUFFER_MAX_SIZE=20
    source "$HOMEBREW_PREFIX/share/zsh-autosuggestions/zsh-autosuggestions.zsh"
    bindkey '^w' autosuggest-execute
    bindkey '^e' autosuggest-accept
    bindkey '^u' autosuggest-toggle
fi
if [[ -n $HOMEBREW_PREFIX && -r "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh" ]]; then
    autoload -Uz +X add-zle-hook-widget 2>/dev/null
    ZSH_HIGHLIGHT_MAXLENGTH=512
    source "$HOMEBREW_PREFIX/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"
fi
bindkey '^L' vi-forward-word
bindkey '^k' up-line-or-search
bindkey '^j' down-line-or-search


