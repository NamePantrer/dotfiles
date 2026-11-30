# ~/.zshrc - 桜 Sakura (symlinked from the dotfiles repo)

export LANG="${LANG:-en_US.UTF-8}"
export EDITOR="nvim"
export VISUAL="nvim"
export PAGER="less"
export MANPAGER="sh -c 'col -bx | bat -l man -p'"
typeset -U path
path=("${HOME}/.local/bin" $path)

HISTFILE="${HOME}/.zsh_history"
HISTSIZE=50000
SAVEHIST=50000
setopt SHARE_HISTORY HIST_IGNORE_ALL_DUPS HIST_REDUCE_BLANKS HIST_VERIFY EXTENDED_HISTORY
setopt AUTO_CD INTERACTIVE_COMMENTS NOMATCH
unsetopt BEEP
bindkey -e

# Completion (zsh-completions adds extra definitions)
fpath=(/usr/share/zsh/site-functions $fpath)
autoload -Uz compinit
compinit -d "${XDG_CACHE_HOME:-$HOME/.cache}/zcompdump"
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Za-z}'
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"

# Sakura colors for fzf
export FZF_DEFAULT_OPTS="--height 40% --layout reverse --border rounded \
  --color=fg:#908caa,bg:-1,hl:#eb6f92,fg+:#e0def4,bg+:#26233a,hl+:#eb6f92 \
  --color=border:#403d52,header:#31748f,gutter:#191724,spinner:#f6c177 \
  --color=info:#9ccfd8,pointer:#f5c2d8,marker:#eb6f92,prompt:#c4a7e7"
export BAT_THEME="ansi"

# Aliases
if command -v eza >/dev/null 2>&1; then
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='eza -lah --icons=auto --group-directories-first --git'
  alias la='eza -A --icons=auto'
  alias lt='eza --tree --level=2 --icons=auto'
else
  alias ls='ls --color=auto'
  alias ll='ls -lah --color=auto'
  alias la='ls -A --color=auto'
fi
alias grep='grep --color=auto'
alias cat='bat -pp'
alias v='nvim' vi='nvim' vim='nvim'
alias py='python'
alias g='git' gs='git status' gd='git diff' ga='git add' gc='git commit' gp='git push'
alias gl='git log --oneline --decorate --graph -20'
alias ..='cd ..' ...='cd ../..'
alias ff='fastfetch'
alias top='btop'
alias hw='sakura-sysinfo'
alias gpu='cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status'

# Tools
command -v zoxide   >/dev/null 2>&1 && eval "$(zoxide init zsh)"
command -v fzf      >/dev/null 2>&1 && source <(fzf --zsh)
command -v starship >/dev/null 2>&1 && eval "$(starship init zsh)"

# Plugins from Arch packages (syntax highlighting must be sourced last)
for _p in \
  /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh; do
  [[ -r "${_p}" ]] && source "${_p}"
done
unset _p
ZSH_AUTOSUGGEST_HIGHLIGHT_STYLE="fg=#6e6a86"

# Greeting: fastfetch + GitHub avatar in the wallpaper palette. Only in an
# interactive zsh that kitty started directly (not in the SUPER+M monitor,
# `kitty -e ...` helpers, nested shells, ssh or tmux).
if [[ -o interactive && "${TERM}" == xterm-kitty && "${SHLVL}" -le 1 \
      && -z "${SAKURA_NO_FETCH:-}" && -z "${SSH_TTY:-}" && -z "${TMUX:-}" ]]; then
  command -v sakura-fetch >/dev/null && sakura-fetch
fi
