export LANG=ja_JP.UTF-8
export LESSCHARSET=utf-8
export BASH_SILENCE_DEPRECATION_WARNING=1
# claude
export PATH="$HOME/.local/bin:$PATH"
# own bin and go bin
export GOPATH=$HOME
export PATH="$HOME/bin:$PATH:/usr/local/go/bin"
# mysql-client
export PATH="/opt/homebrew/opt/mysql-client/bin:$PATH"
# tfenv
export PATH="$HOME/src/github.com/tfutils/tfenv/bin:$PATH"
# pyenv
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
if command -v pyenv >/dev/null 2>&1; then
  eval "$(pyenv init - bash)"
fi
# gnu-sed overwrite sed
export PATH="/usr/local/opt/gnu-sed/libexec/gnubin:$PATH"
# wasm
export PATH="/Users/ikezoe0309/.wasmer/globals/wapm_packages/.bin:$PATH"
# asdf
export PATH="${ASDF_DATA_DIR:-$HOME/.asdf}/shims:$PATH"

# Source global definitions
if [ -f /etc/bashrc ]; then
	. /etc/bashrc
fi

# ctrl+s で出力がロックされてしまうのを防ぐ
stty stop undef

# history にコマンド実行時刻を記録する
HISTTIMEFORMAT='[%Y-%m-%d %T] '

# ターミナルで制御シーケンスが壊れたのを直す設定
if [ -t 1 ]; then
  printf '\e[?2004l'
fi

#########################################
# OSごとの設定
#########################################
case "${OSTYPE}" in
# mac
darwin*)
  eval "$(/opt/homebrew/bin/brew shellenv)"
  eval "$(anyenv init -)"
  # bash_completion for mac
  [[ -r "/opt/homebrew/etc/profile.d/bash_completion.sh" ]] && . "/opt/homebrew/etc/profile.d/bash_completion.sh"
  #########################################
  # alias
  #########################################
  alias ls='ls -CFG'
  alias ll='ls -AlFhG'
  alias la='ls -CFalG'
  ;;
# linux
linux*)
  # bash_completion for linux
  if [ -f /etc/profile.d/bash_completion.sh ]; then
      source /etc/profile.d/bash_completion.sh
  fi
  alias ls='ls -CF'
  alias ll='ls -AlFh --show-control-chars --color=auto'
  alias la='ls -CFal'
  ;;
esac
#command -v asdf >/dev/null && . <(asdf completion bash)
# 共通
alias mv='mv -i'
alias rm='rm -i'
alias cp='cp -i'
#alias ps='ps --sort=start_time'
# git
alias g='git'
# docker
alias fig=docker-compose
# screen
export SCREENDIR=~/.screens
alias sc=screen
alias scx='sc -x'
alias scr='sc -R'
alias scs='sc -S'
alias scl='sc -list'
alias scw='sc -wipe'
# tmux
alias tm='tmux'
# xargs
alias xs='xargs'
# peco
alias pc='peco'
# repo
alias repo='cd $(ghq root)/$(ghq list | peco)'
alias sw='git branch | peco | xargs git switch'
alias rpsw='repo && sw'
# git worktree
# マージ済み（通常マージ / リモートブランチ削除済み=squash想定）の worktree を削除
wt-clean() {
  local quiet= fetch=1 opt
  for opt in "$@"; do
    case "$opt" in
      -q) quiet=1 ;;
      --no-fetch) fetch= ;;
    esac
  done
  git rev-parse --git-dir >/dev/null 2>&1 || return 0
  [ -n "$fetch" ] && git fetch --prune --quiet
  git worktree prune

  local base main_wt cur_wt merged gone
  base=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null || echo origin/main)
  main_wt=$(git worktree list --porcelain | awk 'NR==1{print $2}')
  cur_wt=$(git rev-parse --show-toplevel)
  merged=$(git branch --merged "$base" --format='%(refname:short)')
  gone=$(git branch --format='%(refname:short) %(upstream:track)' | awk '$2=="[gone]"{print $1}')

  local path branch
  git worktree list --porcelain | awk '/^worktree /{p=$2} /^branch /{sub("refs/heads/","",$2); print p, $2}' |
  while read -r path branch; do
    { [ "$path" = "$main_wt" ] || [ "$path" = "$cur_wt" ]; } && continue
    printf '%s\n%s\n' "$merged" "$gone" | grep -qxF "$branch" || continue
    if git worktree remove "$path" 2>/dev/null; then
      git branch -D "$branch" >/dev/null
      [ -n "$quiet" ] || echo "removed: $path ($branch)"
    else
      [ -n "$quiet" ] || echo "skip (未コミット変更あり): $path ($branch)"
    fi
  done
}
# worktree を選んで破棄（未マージでも削除）
wt-rm() {
  local line path branch
  line=$(git worktree list | sed 1d | peco) || return
  [ -z "$line" ] && return
  path=$(echo "$line" | awk '{print $1}')
  branch=$(echo "$line" | sed -n 's/.*\[\(.*\)\]$/\1/p')
  printf 'remove %s (%s)? [y/N] ' "$path" "$branch"
  read -r ans
  [ "$ans" = y ] || return
  git worktree remove --force "$path" && [ -n "$branch" ] && git branch -D "$branch"
}
wt() {
  local dir
  wt-clean -q --no-fetch
  dir=$(git worktree list | peco | awk '{print $1}')
  [ -n "$dir" ] && cd "$dir"
}
# 機能ごとの関数群（aws / ssm など）を ~/.bashrc.d から読み込む
for _f in ~/.bashrc.d/*.bash; do
  [ -r "$_f" ] && . "$_f"
done
unset _f

#########################################
# PS1
#########################################
# git-completion.bash / git-prompt.sh
#
if [ -f ~/bin/git-completion.bash ]; then
    source ~/bin/git-completion.bash
fi
if [ -f ~/bin/git-prompt.sh ]; then
    source ~/bin/git-prompt.sh
fi
GIT_PS1_SHOWDIRTYSTATE=true
GIT_PS1_SHOWUNTRACKEDFILES=true
GIT_PS1_SHOWSTASHSTATE=true
GIT_PS1_SHOWUPSTREAM=auto

# PS1 setting
#color mapping
unset -v _color_map
#_color_map=(${_color_map[*]} 0)   # black
_color_map=(${_color_map[*]} 1)   # red
_color_map=(${_color_map[*]} 2)   # green
_color_map=(${_color_map[*]} 3)   # yellow
_color_map=(${_color_map[*]} 4)   # blue
_color_map=(${_color_map[*]} 5)   # magenta
_color_map=(${_color_map[*]} 6)   # cyan
_color_map=(${_color_map[*]} 7)   # white

# Coloring hostname and username
_cl_host_index=$(/usr/bin/python3 -c 'print(hash("'$HOSTNAME'") % '${#_color_map[*]}')')
_cl_user_index=$(/usr/bin/python3 -c 'print(hash("'$USER'") % '${#_color_map[*]}')')

# color setting
_colored_host=$(echo -e "\e[03${_color_map[${_cl_host_index}]}m\H\e[m")
_colored_user=$(echo -e "\e[03${_color_map[${_cl_user_index}]}m\u\e[m")

# prompt setting
PS1="\[[\t] ${_colored_user}@${_colored_host}:\[\033[35m\]\w\[\033[00m\]\]"'$(__git_ps1)\n$ '
