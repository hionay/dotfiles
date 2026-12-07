# p10k instant prompt: must stay at top
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Keep PATH deduped so re-sourcing this file does not stack entries
typeset -U path PATH

# Homebrew: must come before OMZ so plugins that call brew find it
eval "$(/opt/homebrew/bin/brew shellenv)"

# Oh My Zsh
export ZSH="$HOME/.oh-my-zsh"
ZSH_THEME="powerlevel10k/powerlevel10k"
plugins=(
  aliases
  brew
  dirhistory
  docker
  eza
  fzf-tab
  golang
  git
  history
  macos
  tmux
  zsh-autosuggestions
  fast-syntax-highlighting
)

zstyle ':omz:plugins:eza' 'git-status' yes
zstyle ':omz:plugins:eza' 'icons' yes

# Fix stale fpath after Homebrew zsh upgrades
fpath+=(/opt/homebrew/share/zsh/functions)

fpath=(~/.zsh/completion $fpath)
source $ZSH/oh-my-zsh.sh

# Environment
export EDITOR="nvim"
export MANPAGER="nvim +Man!"
export XDG_CONFIG_HOME="$HOME/.config"
export HOMEBREW_NO_AUTO_UPDATE=1
export HOMEBREW_NO_ASK=1
export PATH="$HOME/.local/bin:$HOME/go/bin:/usr/local/go/bin:$PATH"
export GOPRIVATE='github.com/hionay/*'

# Aliases
alias v="nvim"
alias vim="nvim"
alias lg="lazygit"
alias tailscale="/Applications/Tailscale.app/Contents/MacOS/Tailscale"
alias myip="curl -s ifconfig.me && echo"
alias nvim-kickstart='NVIM_APPNAME="nvim-kickstart" nvim'
alias copy="pbcopy"
alias paste="pbpaste"

# Antigravity CLI
agy() {
  GOOGLE_CLOUD_PROJECT=poltio-dev command agy "$@"
}

gemini() {
  GOOGLE_CLOUD_PROJECT=poltio-dev command gemini "$@"
}

# Drop-in replacements
alias cat="bat --paging=never"
alias top="btop"
alias find="fd"
alias grep="rg"

btop() {
  local theme
  if [[ "$(defaults read -g AppleInterfaceStyle 2>/dev/null)" == "Dark" ]]; then
    theme="kanagawa-dragon"
  else
    theme="kanagawa-lotus"
  fi
  sed -i '' "s/^color_theme = .*/color_theme = \"$theme\"/" "$(realpath ~/.config/btop/btop.conf)"
  command btop "$@"
}

# Docker
alias dps="docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}\t{{.Ports}}'"
dex() { docker exec -it "$1" "${2:-sh}" }
dlog() { docker logs -f "$1" }

# Tmux
t() { tmux new-session -As "${1:-main}" }
# feat [branch]: switch to the branch's worktree (picker if none given, new
# branch if unknown), name the tmux window after it, then open nvim there
feat() {
  local from=$PWD
  # the picker exits 0 on Esc too, so an unchanged directory means cancelled
  if [[ -z $1 ]]; then wt switch && [[ $PWD != "$from" ]] || return
  elif [[ -n $(git for-each-ref --format=x "refs/heads/$1" "refs/remotes/*/$1") ]]; then wt switch "$1" || return
  else wt switch -c "$1" || return
  fi
  [[ -n $TMUX ]] && tmux rename-window -t "$TMUX_PANE" "$(git branch --show-current)"
  nvim
}

# plans [project] [-a]: open plans with their PR states, done/dropped only with -a
plans() {
  local root=${PLANS_DIR:-$HOME/plans} all= proj=* a f st repo pr s line n m
  local -a prs v
  for a in "$@"; do [[ $a == -a ]] && all=1 || proj=$a; done
  for f in $root/$~proj/*.md(N); do
    st=draft repo= prs=()
    # without front matter yq parses the markdown body as YAML and fails
    if [[ $(head -1 $f) == --- ]]; then
      v=("${(@f)$(yq --front-matter=extract '.status // "draft", .repo // "", (.prs // [] | join(" "))' $f 2>/dev/null)}")
      st=${v[1]:-invalid} repo=$v[2] prs=(${=v[3]})
    fi
    [[ -z $all && $st == (done|dropped) ]] && continue
    line= n=0 m=0
    for pr in $prs; do
      s=$(gh pr view $pr -R $repo --json state -q .state 2>/dev/null || print '?')
      line+=" #$pr:$s"; ((++n)); [[ $s == MERGED ]] && ((++m))
    done
    (( n && m == n )) && [[ $st == active ]] && line+="  <- all merged"
    printf '%-8s %s%s\n' $st ${f#$root/} $line
  done | sort
}

# plan <slug> [title...]: capture a draft plan for the current repo; with no title, open it in the editor
plan() {
  # a slash or dot would write outside the project folder, where plans never looks
  [[ $1 =~ '^[a-z0-9][a-z0-9-]*$' ]] || { print -u2 'usage: plan <slug> [title...], slug in a-z 0-9 -'; return 1 }
  # the common dir is the main checkout's .git, so worktrees map to the same project
  local common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
  [[ -n $common ]] || { print -u2 'plan: not in a git repo'; return 1 }
  local f=${PLANS_DIR:-$HOME/plans}/${common:h:t}/$1.md url=$(git remote get-url origin 2>/dev/null) repo=
  [[ $url == *github.com[:/]* ]] && repo=${${${url#*github.com[:/]}%/}%.git}
  if [[ -e $f ]]; then
    (( $# > 1 )) && { print -u2 "plan: $f exists"; return 1 }
  else
    mkdir -p ${f:h}
    printf -- '---\nstatus: draft\nrepo: %s\nprs: []\nblocked_by: []\n---\n# %s\n\n## Why\n\n## Log\n- %s Captured.\n' \
      "$repo" "${${*[2,-1]}:-$1}" "$(date +%F)" > $f
  fi
  (( $# > 1 )) && print $f || ${EDITOR:-nvim} $f
}

# pgo <slug> [claude args...]: label the pane and start an agent on the plan; continue it if its worktree exists
pgo() {
  [[ $1 =~ '^[a-z0-9][a-z0-9-]*$' ]] || { print -u2 'usage: pgo <slug> [claude args...]'; return 1 }
  local common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
  [[ -n $common ]] || { print -u2 'pgo: not in a git repo'; return 1 }
  local root=${PLANS_DIR:-$HOME/plans} slug=$1 wt=${common:h}/.claude/worktrees/$1
  local f=$root/${common:h:t}/$slug.md
  [[ -f $f ]] || { print -u2 "pgo: no plan $f"; return 1 }
  shift
  [[ -n $REX_BLOCK ]] && rex block rename $slug
  if [[ -d $wt ]]; then
    cd $wt && claude "continue $f from its last Log line" "$@"
  else
    claude "implement $f" -w $slug "$@"
  fi
}

# Utils
mkcd() { mkdir -p "$1" && cd "$1" }
serve() { python3 -m http.server "${1:-8000}" }
ports() { lsof -iTCP -sTCP:LISTEN -n -P }
reload() { exec zsh }   # fresh process: re-sourcing would re-wrap the ZLE widgets
extract() {
  case "$1" in
    *.tar.gz|*.tgz) tar xzf "$1" ;;
    *.tar.bz2)      tar xjf "$1" ;;
    *.tar.xz)       tar xJf "$1" ;;
    *.zip)          unzip "$1" ;;
    *.gz)           gunzip "$1" ;;
    *.rar)          unrar x "$1" ;;
    *)              echo "unknown archive: $1" ;;
  esac
}

# FZF interactive
fco() {
  local b
  b=$(git branch -a --format='%(refname:short)' |
    sed -e 's|^origin/||' -e '/^origin$/d' | sort -u | fzf) || return
  [[ -n $b ]] && git checkout "$b"
}
fkill() {
  local p
  p=$(ps aux | fzf --header-lines=1 | awk '{print $2}') || return
  [[ -n $p ]] && kill -9 "$p"
}
fcd() {
  local d
  d=$(fd --type d | fzf) || return
  [[ -n $d ]] && cd "$d"
}

# Git
# 'command' bypasses the rg alias above: rg would read \| as a literal pipe,
# so the filter would match nothing and -d would eat main/master/dev.
git-clean() {
  git branch --merged "${1:-main}" |
    command grep -vE '^\*|^[[:space:]]*(main|master|dev)$' |
    xargs git branch -d
}
alias ghb="gh browse"

# macOS
alias localip="ipconfig getifaddr en0"
alias flush="dscacheutil -flushcache && killall -HUP mDNSResponder"
alias o="open ."

# Debug
alias path='echo $PATH | tr ":" "\n"'
alias zsh-time="time zsh -i -c exit"

# Shell behavior
setopt HIST_IGNORE_SPACE
setopt CORRECT

# Update everything
upa() {
  brew update && brew upgrade && brew cleanup && brew autoremove && brew doctor
  npm update -g
  gh extension upgrade --all
  gup update
  omz update
}

[[ -f ~/.zsh_secrets ]] && source ~/.zsh_secrets

# Tool integrations
source ~/.orbstack/shell/init.zsh 2>/dev/null || true
(( $+commands[fzf] )) && source <(fzf --zsh)
(( $+commands[fx] )) && source <(fx --comp zsh)
# keep tool dirs out of zoxide (and the sesh picker); $HOME is zoxide's default
export _ZO_EXCLUDE_DIRS="$HOME:$HOME/.local:$HOME/.local/*:$HOME/.tmux:$HOME/.tmux/*:$HOME/.oh-my-zsh:$HOME/.oh-my-zsh/*:$HOME/go/bin"
(( $+commands[zoxide] )) && eval "$(zoxide init zsh)"

[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# bun completions
[ -s "/Users/hio/.bun/_bun" ] && source "/Users/hio/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

if command -v wt >/dev/null 2>&1; then eval "$(command wt config shell init zsh)"; fi

# Mole shell completion
if output="$(mole completion zsh 2>/dev/null)"; then eval "$output"; fi
