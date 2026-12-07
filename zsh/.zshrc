# ZSH GUARD - Exit if not running zsh interactively
[[ $- != *i* ]] && return

# ~/.zshrc: executed by zsh for interactive shells

# History configuration
HISTSIZE=1000
SAVEHIST=2000
HISTFILE=~/.zsh_history

# History options (equivalent to bash HISTCONTROL=ignoreboth)
setopt HIST_FCNTL_LOCK          # Proper file locking mechanism
setopt HIST_SAVE_BY_COPY        # Write to temp_file -> Actual file
setopt HIST_IGNORE_SPACE        # Ignore commands starting with space
setopt HIST_IGNORE_DUPS         # Don't record duplicate commands
setopt APPEND_HISTORY           # Append to history file
setopt INC_APPEND_HISTORY       # Write to history immediately

# Enable extended globbing (equivalent to shopt -s globstar)
setopt EXTENDED_GLOB

# Check window size after each command (equivalent to shopt -s checkwinsize)
# This is handled automatically by zsh

# Make less more friendly for non-text input files
[ -x /usr/bin/lesspipe ] && eval "$(SHELL=/bin/sh lesspipe)"

# Set variable identifying the chroot you work in (used in prompt)
if [[ -z "${debian_chroot:-}" && -r /etc/debian_chroot ]]; then
    debian_chroot=$(cat /etc/debian_chroot)
fi

# Set a fancy prompt (non-color, unless we know we "want" color)
case "$TERM" in
    xterm-color|*-256color) color_prompt=yes;;
esac

# Uncomment for a colored prompt, if the terminal has the capability; turned
# off by default to not distract the user: the focus in a terminal window
# should be on the output of commands, not on the prompt
#force_color_prompt=yes

if [[ -n "$force_color_prompt" ]]; then
    if [[ -x /usr/bin/tput ]] && tput setaf 1 >&/dev/null; then
        # We have color support; assume it's compliant with Ecma-48
        # (ISO/IEC-6429). (Lack of such support is extremely rare, and such
        # a case would tend to support setf rather than setaf.)
        color_prompt=yes
    else
        color_prompt=
    fi
fi

# Load colors for zsh
autoload -U colors && colors

# Set prompt based on color support
if [[ "$color_prompt" = yes ]]; then
    PROMPT='${debian_chroot:+($debian_chroot)}%{$fg_bold[green]%}%n@%m%{$reset_color%}:%{$fg_bold[blue]%}%~%{$reset_color%}$ '
else
    PROMPT='${debian_chroot:+($debian_chroot)}%n@%m:%~$ '
fi
unset color_prompt force_color_prompt

# If this is an xterm set the title to user@host:dir
case "$TERM" in
xterm*|rxvt*)
    precmd() {
        print -Pn "\e]0;${debian_chroot:+($debian_chroot)}%n@%m: %~\a"
    }
    ;;
esac

# Enable color support of ls and also add handy aliases
if [[ -x /usr/bin/dircolors ]]; then
    if [[ -r ~/.dircolors ]]; then
        eval "$(dircolors -b ~/.dircolors)"
    else
        eval "$(dircolors -b)"
    fi
    alias ls='ls --color=auto'
    alias grep='grep --color=auto'
    alias fgrep='fgrep --color=auto'
    alias egrep='egrep --color=auto'
fi

# Colored GCC warnings and errors
#export GCC_COLORS='error=01;31:warning=01;35:note=01;36:caret=01;32:locus=01:quote=01'

# Some more ls aliases
alias v="nvim"
alias t="tmux"
alias m="multipass"
alias ls="eza --icons --group-directories-first -a"
alias ll='ls -alF'
alias la='ls -A'
alias l='ls -CF'
alias gc="git commit -S -s -m"
alias gd="git rm -r --cached"
alias ga="git add"
alias gs="git status"
alias gd="git diff"
alias gp="git push -u"
alias gr="git restore --staged" # revert git add
alias tf="terraform"
alias cr="cargo r"
alias cb="cargo b"
alias ct="cargo t"
alias cf="cargo fmt"
alias cc="cargo clippy"
alias cdo="cargo doc --open"
alias bcr="RUST_BACKTRACE=1 cargo r"
alias gcp="gcloud"
alias cdh="cd ~"
alias seg="$HOME/bin/tools/segregate"
alias ..="cd .."
alias ...="cd ../../"
alias ....="cd ../../../"
alias fzfp="fzf --preview='bat --color=always {}'"

# fzf shell integration: Ctrl+R history, Ctrl+T file picker, Alt+C cd into dir, ** completion
source <(fzf --zsh)
alias set80="echo 80 | sudo tee /sys/class/power_supply/BAT1/charge_control_end_threshold"
alias tainted="/home/psychopunk_sage/scripts/kernel-chktaint"
alias claude.config="v ~/.config/Claude/claude_desktop_config.json"

alias zshrc="v ~/.zshrc"
alias sz="source ~/.zshrc"
alias bashrc="v ~/.bashrc"
alias sb="source ~/.bashrc"
alias starship.toml="v ~/.config/starship/starship.toml"
alias ssh.config="v ~/.ssh/config"
alias etc.hosts="sudo nvim /etc/hosts"
alias ssh.key="ssh-keygen -t ed25519 -C" # Add email afterwards
alias vpn="pritunl-client-electron"
alias git.init.p="~/.config/scripts/git-init.sh --personal" # followed by repo-name
alias git.init.w="~/.config/scripts/git-init.sh --work" # followed by repo-name
alias git.init.s="~/.config/scripts/git-init.sh --seizeum" # followed by repo-name

# Alias (Nav)
alias put="wl-paste"
alias lfx="cd ~/dev/Workplace/LFX"
alias obs="flatpak run com.obsproject.Studio"
alias fpc="cd /home/psychopunk_sage/dev/Workplace/LFX/fabric-private-chaincode"
alias copy="wl-copy"
alias telos="cd /home/psychopunk_sage/AP/telos"
alias watcher="cd /home/psychopunk_sage/dev/Workplace/Supra/supranova-watcher"
alias supra-dev='cd ~/dev/Workplace/Supra/smr-moonshot && export CARGO_NET_GIT_FETCH_WITH_CLI=true && export GIT_SSH_COMMAND="ssh -i ~/.ssh/github/supra-github -o IdentitiesOnly=yes"'
alias workplace="cd ~/dev/Workplace/"
alias eth-supra="cd /home/psychopunk_sage/dev/Workplace/Supra/supra-interoperability-solutions/hypernova/eth-supra"
alias bsc-supra="cd /home/psychopunk_sage/dev/Workplace/Supra/supra-interoperability-solutions/hypernova/bsc-supra"
alias supra-eth="cd /home/psychopunk_sage/dev/Workplace/Supra/supra-interoperability-solutions/hypernova/supra-eth"
alias session_closer="v /home/psychopunk_sage/.claude/agents/session-closer.md"


# unalias docker-compose 2>/dev/null || true
# docker-compose() {
#     docker compose "$@"
# }

# Add an "alert" alias for long running commands. Use like so:
#   sleep 10; alert
alias alert='notify-send --urgency=low -i "$([ $? = 0 ] && echo terminal || echo error)" "$(fc -ln -1 | sed -e '\''s/^\s*[0-9]\+\s*//;s/[;&|]\s*alert$//'\'')"'

# Alias definitions.
# You may want to put all your additions into a separate file like
# ~/.bash_aliases, instead of adding them here directly.
if [[ -f ~/.bash_aliases ]]; then
    source ~/.bash_aliases
fi

# Load Cargo environment if it exists
if [[ -f "$HOME/.cargo/env" ]]; then
    source "$HOME/.cargo/env"
fi

# Enable completion system
autoload -Uz compinit
compinit

# Enable bash completion compatibility (only if needed)
autoload -U +X bashcompinit && bashcompinit

# Load zsh completions if available (preferred over bash completions)
if [[ -d /usr/share/zsh/site-functions ]]; then
    fpath=(/usr/share/zsh/site-functions $fpath)
fi

if [[ -d /usr/share/zsh/functions/Completion ]]; then
    fpath=(/usr/share/zsh/functions/Completion $fpath)
fi

# Only load bash completions if zsh equivalents aren't available
# and only for specific tools that need it
if [[ -f /usr/share/bash-completion/completions/git ]] && ! command -v _git >/dev/null 2>&1; then
    source /usr/share/bash-completion/completions/git
fi

# Starship prompt (this will override the PROMPT set above)
if command -v starship >/dev/null 2>&1; then
    eval "$(starship init zsh)"
    export STARSHIP_CONFIG=~/.config/starship/starship.toml
fi

export NVM_DIR="$HOME/.nvm"
[ -s "$NVM_DIR/nvm.sh" ] && \. "$NVM_DIR/nvm.sh"  # This loads nvm
[ -s "$NVM_DIR/bash_completion" ] && \. "$NVM_DIR/bash_completion"  # This loads nvm bash_completion

# Golang
export PATH=$PATH:/usr/local/go/bin

# pyenv
export PYENV_ROOT="$HOME/.pyenv"
export PATH="$PYENV_ROOT/bin:$PATH"
eval "$(pyenv init --path)"

# local binary folder -> Path
export PATH="/home/psychopunk_sage/.local/bin:$PATH"

# Hyprland config <can be removed>
export GDK_SCALE=2
export QT_SCALE_FACTOR=2

# Hyperledger Fabric bin
export PATH=$PATH:/home/psychopunk_sage/bin/fabric
# FABRIC_CFG_PATH only inside fabric-samples; a global value breaks FSC's configtxgen tests.
_fabric_cfg() {
  local samples=/home/psychopunk_sage/dev/Workplace/LFX/fabric-samples
  if [[ $PWD == $samples || $PWD == $samples/* ]]; then
    export FABRIC_CFG_PATH=$samples/config/
  else
    unset FABRIC_CFG_PATH
  fi
}
typeset -ga chpwd_functions
chpwd_functions+=(_fabric_cfg)
_fabric_cfg

# Fabric Private Chaincode (FPC)
export FAB_BINS=/home/psychopunk_sage/bin/fabric-v3/bin
export FPC_PATH=/home/psychopunk_sage/dev/Workplace/LFX/fabric-private-chaincode
export NANOPB_PATH=/home/psychopunk_sage/bin/nanopb

# Fabric Smart Client
export FSC_PATH=/home/psychopunk_sage/dev/Workplace/LFX/fabric-smart-client

# SSH-Agent : Supra
# # SSH Agent auto-start for company work
if [ -z "$SSH_AUTH_SOCK" ] && [[ "$PWD" == *"/dev/Workplace/Supra"* ]]; then
    eval "$(ssh-agent -s)"
    ssh-add ~/.ssh/github/supra-github 2>/dev/null
fi
export CLI_PROFILE_PASSWORD="Blue!Tiger99@Moon.PROFILE"                                                                                                      
export NODE_IDENTITY_PASSWORD="Blue!Tiger99@Moon.NODE" 

export PATH="/home/psychopunk_sage/go/bin:$PATH"
export SUPRA_TEST_PRIV_KEY="0xb2d3ed5408d14886aa3b7f3f0c6b7f51a54d013ea052d1a827f7f0f4c42e3e40"
export VAULT_ADDR="https://node.manage.supra.com:8200"

# For BCC python package
export PYTHONPATH=/usr/lib/python3/dist-packages:$PYTHONPATH

# API Keys
export ANTHROPIC_API_KEY="your-api-key-here"

# PERFORMANCE SAVER MODE
export CARGO_BUILD_JOBS=6
# export RUSTFLAGS="-Ccodegen-units=1"

# SUPRA
export VAULT_ADDR="https://node.manage.supra.com:8200"

# Random char generator:
randhex () {
  python3 -c "import secrets,sys; n=int(sys.argv[1]); print(secrets.token_hex((n+1)//2)[:n])" "$1"
}

# bun completions
[ -s "/home/psychopunk_sage/.bun/_bun" ] && source "/home/psychopunk_sage/.bun/_bun"

# bun
export BUN_INSTALL="$HOME/.bun"
export PATH="$BUN_INSTALL/bin:$PATH"

# fish-style history suggestions
[ -f /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh ] && source /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh

# command syntax highlighting - must be sourced last
[ -f /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ] && source /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

. "$HOME/.local/share/../bin/env"

# Disable graphify's daily dated-backup snapshots of graphify-out/ (semantic/curated
# graphs otherwise get a graphify-out/YYYY-MM-DD/ folder on every rebuild, never pruned).
export GRAPHIFY_NO_BACKUP=1

# Added by flyctl installer
export FLYCTL_INSTALL="/home/psychopunk_sage/.fly"
export PATH="$FLYCTL_INSTALL/bin:$PATH"
export SCCACHE_CACHE_SIZE="7G"

# Run a command with the QNX SDP 8.0 environment (the env script is bash-only)
qnx() { bash -c 'source ~/qnx800/qnxsdp-env.sh >/dev/null && exec "$@"' qnx "$@"; }
# Run x86_64-pc-qnx binaries (cargo run/test) on the QNX target over SSH
export CARGO_TARGET_X86_64_PC_QNX_RUNNER="$HOME/dev/ll/mio-qnx/qnx-async-rust/ci/qnx-runner.sh"
