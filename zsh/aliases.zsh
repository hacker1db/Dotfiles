alias reload!='source ~/.zshrc'
alias r!='reload!'
alias e!="nvim $DOTFILES/config/nvim/init.lua"
if ls --color > /dev/null 2>&1; then
    colorflag="--color"
else
    colorflag="-G"
fi

alias vim="nvim"
alias vi="nvim"
alias code="nvim"
alias f="flutter"
alias gitpulla='find . -mindepth 1 -maxdepth 1 -type d -print -exec git -C {} pull \;'
alias ..='cd ..'
alias ...='cd ../..'
alias ....="cd ../../.."
alias .....="cd ../../../.."
alias cat='bat'
alias bathelp='bat --plain --language=help'
alias tf="terraform"
(( $+commands[oc] )) || alias oc="opencode"
alias p="pnpm"
alias pn="pnpm"
alias pna="pnpm audit"
alias l="ls -lah ${colorflag}"
alias la="ls -AF ${colorflag}"
if [[ -x "$(command -v eza)" ]]; then
  alias ll="eza --icons --git --long -a"
  alias l="eza --icons --git --all --long"
fi
alias lld="ls -l | grep ^d"
alias rmf="rm -rf"
alias tree='eza -l --icons --tree -a -g'
alias wv='gh repo view --web'
# moving dir 
alias sites='cd $CODE_DIR/Sites/'
alias notes='cd $HOME/notes/SecondBrain'

alias grep='grep --color=auto'
alias df='df -h'
alias du='du -h -c'
alias dotfiles='cd "$DOTFILES"'
alias tfd="terraform apply --destroy --auto-approve"
alias tfp="terraform plan"
alias tfa="terraform apply --auto-approve"

alias ios='open /Applications/Xcode.app/Contents/Developer/Applications/Simulator.app'
alias jwtp='jwt $(pbpaste)' 
alias lzd='lazydocker'
alias docker='podman'


alias publicip="pwsh -c '(Invoke-WebRequest ifconfig.me/ip).Content.Trim()'"
alias localip="ipconfig getifaddr en1"
alias ips="ifconfig -a | perl -nle'/(\d+\.\d+\.\d+\.\d+)/ && print $1'"
alias flush="dscacheutil -flushcache"

alias sniff="sudo ngrep -d 'en1' -t '^(GET|POST) ' 'tcp and port 80'"
alias httpdump="sudo tcpdump -i en1 -n -s 0 -w - | grep -a -o -E \"Host\: .*|GET \/.*\""

alias trimcopy="tr -d '\n' | pbcopy"

alias cleanup="find . -name '*.DS_Store' -type f -ls -delete"

alias fs="stat -f \"%z bytes\""

alias rot13='tr a-zA-Z n-za-mN-ZA-M'

alias emptytrash="sudo rm -rfv /Volumes/*/.Trashes; rm -rfv ~/.Trash"

alias hidedesktop="defaults write com.apple.finder CreateDesktop -bool false && killall Finder"
alias showdesktop="defaults write com.apple.finder CreateDesktop -bool true && killall Finder"

# One of @janmoesen’s ProTip™s
for method in GET HEAD POST PUT DELETE TRACE OPTIONS; do
    alias "$method"="lwp-request -m '$method'"
done

alias stfu="osascript -e 'set volume output muted true'"
alias pumpitup="osascript -e 'set volume 10'"

alias chromekill="ps ux | grep '[C]hrome Helper --type=renderer' | grep -v extension-process | tr -s ' ' | cut -d ' ' -f2 | xargs kill"

alias chrome="/Applications/Google\\ \\Chrome.app/Contents/MacOS/Google\\ \\Chrome"
alias canary="/Applications/Google\\ Chrome\\ Canary.app/Contents/MacOS/Google\\ Chrome\\ Canary"
alias rundj="python manage.py runserver 7000"
alias httpgui="open\ /Applications/HTTPie.app"

alias azlocations='az account list-locations -o table'
alias azlogin='az login'
alias azlogout='az logout'
alias customrole="az role definition list --custom-role-only true --output json --query '[].{roleName:roleName, roleType:roleType, id:id}'"

alias chatgpt='open /Applications/ChatGPT.app'
alias cc='claude-personal'
alias ccc='claude-personal --continue'
alias cf='claude-foundry'
alias cfc='claude-foundry --continue'
alias cw='claude-subscription'
alias cwc='claude-subscription --continue'
alias co='copilot'
alias coc='copilot --continue'
alias ay='agy --mode auto --sandbox'
alias ayc='agy --mode auto --sandbox --continue'
alias xp='codex --approve-for-me'
alias xpc='codex resume --last'
alias xf='codex-foundry --approve-for-me'
alias xfc='codex-foundry resume --last'

alias devtoy='open /Applications/DevToy.app'

alias sbon='brew services start sketchybar'
alias sboff='brew services stop sketchybar'

if command -v kubectl &> /dev/null; then
    alias k=kubectl
    compdef __start_kubectl k
fi

alias ga='git add'
alias gb='git branch'
alias gl='git pull'
alias gp='git push'
alias gd='hunk diff'
alias gdc='git diff --cached --name-only --relative --diff-filter=d -z | xargs -0 bat --diff --'
alias gs='git s'
alias gss='git stash save'
alias gsp='git stash pop'
alias gmv='git mv'
alias grm='git rm'
alias grn='git-rename'
alias glog="git l"
alias gcm="git commit -am"
alias gcs="git commit -S -am"
alias gds='hunk diff --staged'
alias git-undo='git reset --soft HEAD~1'
alias git-count='git shortlog -sn'
alias git-undopush="git push -f origin HEAD^:master"
alias cpbr="git rev-parse --abbrev-ref HEAD | pbcopy"
alias gcb="git rev-parse --abbrev-ref HEAD | pbcopy"
alias sch="git rev-parse HEAD | pbcopy"
alias gr='[ ! -z `git rev-parse --show-cdup` ] && cd `git rev-parse --show-cdup || pwd`'
alias sub-pull='git submodule foreach git pull origin master'
alias gcc='git-clean-merged'
alias wtm='wt main'

alias ta='tmux attach'
alias tls='tmux ls'
alias tat='tmux attach -t'
alias tns='tmux new-session -s'
