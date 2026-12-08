# Powerlevel10k instant prompt. 
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Change PATH
typeset -U path
export DYLD_FALLBACK_LIBRARY_PATH="/opt/homebrew/lib:${DYLD_FALLBACK_LIBRARY_PATH:-$HOME/lib:/usr/local/lib:/usr/lib}"
export PATH=$HOME/.local/bin:/usr/local/bin:$PATH
if [[ -x /opt/homebrew/bin/brew ]]; then
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi

# Plugins (zsh-syntax-highlighting must be last)
plugins=(git zsh-autosuggestions zsh-bat zsh-syntax-highlighting)

# Oh my zsh 
export ZSH=$HOME/.oh-my-zsh
ZSH_THEME="powerlevel10k/powerlevel10k"
source $ZSH/oh-my-zsh.sh

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

# Set default terminal
export TERMINAL=kitty

# vi 
set -o vi

# Pyenv
export PYENV_ROOT="$HOME/.pyenv"
[[ -d $PYENV_ROOT/bin ]] && export PATH="$PYENV_ROOT/bin:$PATH"
if command -v pyenv >/dev/null; then
  eval "$(pyenv init -)"
  eval "$(pyenv virtualenv-init -)"
fi

# Neovim
export PATH="$PATH:/opt/nvim/"

function nvimvenv {
  if [[ -n "$VIRTUAL_ENV" && -f "$VIRTUAL_ENV/bin/activate" ]]; then
    # Subshell: the venv state of the calling shell stays unchanged.
    (source "$VIRTUAL_ENV/bin/activate" && command nvim "$@")
  else
    command nvim "$@"
  fi
}

alias nvim=nvimvenv
alias vi=nvim

# rmw: "rm" moves to the waste folder, "purge" deletes permanently.
# "purge" hides /usr/sbin/purge; use "command purge" for that tool.
if command -v rmw >/dev/null; then
  alias rm=rmw
  alias purge='command rm'
fi

# batcat
export MANROFFOPT="-c"

# gnu sed
export PATH="/opt/homebrew/opt/gnu-sed/libexec/gnubin:$PATH"
