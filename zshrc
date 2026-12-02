# Plugins.
fpath+=~/.rsrc/zsh/zsh-completions/src
fpath+=~/.rsrc/zsh/zsh-jj/functions
source ~/.rsrc/zsh/zsh-async/async.zsh
source ~/.rsrc/zsh/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
source ~/.rsrc/zsh/zsh-history-substring-search/zsh-history-substring-search.zsh

# Basic prompt.
ssh_host() {
  # Show host only when connected via SSH.
  [[ "$SSH_CONNECTION" != '' ]] && echo "%m:" || echo ""
}
autoload -U colors && colors
setopt prompt_subst
ZLE_RPROMPT_INDENT=0
PROMPT="%(!|%{$fg[red]%}#|%{$fg[green]%}$) %{$reset_color%}"
RPROMPT="%{$fg[green]%}\$(ssh_host)%~%{$reset_color%}"

# VCS status in prompt.
autoload -Uz vcs_info
zstyle ':vcs_info:*' enable jj git
zstyle ':vcs_info:*' check-for-changes true
zstyle ':vcs_info:*' unstagedstr '%{$fg[red]%}M%{$reset_color%}'
zstyle ':vcs_info:*' stagedstr '%{$fg[magenta]%}M%{$reset_color%}'
zstyle ':vcs_info:*' formats '%u%c%m %{$fg[green]%}%b %r/%S%{$reset_color%}'
zstyle ':vcs_info:git*+set-message:*' hooks git-untracked git-st
+vi-git-untracked() {
    if [[ $(git rev-parse --is-inside-work-tree 2> /dev/null) == 'true' ]] && \
       git status --porcelain | grep -m 1 '^??' &>/dev/null
    then
       hook_com[misc]='%{$fg[yellow]%}?%{$reset_color%}'
    fi
}
+vi-git-st() {
    # Adapted from vcs_info-examples.
    local ahead behind
    local -a gitstatus
    git rev-parse ${hook_com[branch]}@{upstream} >/dev/null 2>&1 || return 0
    local -a ahead_and_behind=(
        $(git rev-list --left-right --count HEAD...${hook_com[branch]}@{upstream} 2>/dev/null)
    )
    ahead=${ahead_and_behind[1]}
    behind=${ahead_and_behind[2]}
    (( $ahead )) && gitstatus+=( "↑${ahead}" )
    (( $behind )) && gitstatus+=( "↓${behind}" )
    hook_com[misc]+="%{$fg[yellow]%}${(j:/:)gitstatus}%{$reset_color%}"
}

# An async right-hand prompt, using zsh-async.
BASIC_RPROMPT=$RPROMPT
prompt_callback() {
    if [ ! -z "$3" ] ; then
        RPROMPT=$3
    else
        RPROMPT=$BASIC_RPROMPT
    fi
    zle && zle reset-prompt
}
prompt_job() {
    cd -q $1
    vcs_info
    print ${vcs_info_msg_0_}
}
prompt_precmd() {
    # Reset the prompt to avoid showing stale data.
    RPROMPT="… $BASIC_RPROMPT"
    zle && zle reset-prompt
    # Then, compute a real prompt.
    async_flush_jobs prompt_worker
    async_job prompt_worker prompt_job $PWD
}
async_start_worker prompt_worker
async_register_callback prompt_worker prompt_callback
add-zsh-hook precmd prompt_precmd

# Control cursor shape, even in vi mode, using DECSCUSR.
# https://ghostty.org/docs/vt/esc/decscusr
zle-line-init() {
  echo -ne "\e[2 q"
}
zle -N zle-line-init
function zle-keymap-select () {
  case $KEYMAP in
  vicmd) echo -ne '\e[2 q';;
  viins|main) echo -ne '\e[6 q';;
  esac
}
zle -N zle-keymap-select

# Backward search, like bash.
bindkey '^R' history-incremental-search-backward

# vi mode.
bindkey -v
# Like modern vim, delete stuff even when I didn't just insert it.
bindkey -M viins '^?' backward-delete-char

# Just a few emacs bindings even though I'm using vi.
bindkey '^A' beginning-of-line
bindkey '^E' end-of-line

# Failed wildcard matches should get passed through.
unsetopt nomatch

# Persistent command history.
export HISTFILE=$HOME/.zsh_history
HISTSIZE=10000
SAVEHIST=10000
setopt inc_append_history
# Do not display in-order duplicates when searching backward in time.
# https://github.com/zsh-users/zsh-history-substring-search/issues/19
setopt hist_ignore_dups
# Currently broken:
# https://github.com/zsh-users/zsh-history-substring-search/issues/46
# setopt hist_find_no_dups
# Do *not* immediately pick up new commands from other concurrent shells,
# which can be super annoying.
unsetopt share_history
# Record the time of each command, which can be useful during forensics.
setopt extended_history

# Look on the FS every time for commands (avoid rehash).
unsetopt hash_cmds
unsetopt hash_dirs

# On Ubuntu, use command installation suggestions.
if [ -e /etc/zsh_command_not_found ]; then
    . /etc/zsh_command_not_found
fi

# zmv
autoload -U zmv

# Keyboard bindings for zsh-history-substring-search.
zmodload zsh/terminfo
bindkey '^[[A' history-substring-search-up
bindkey '^[[B' history-substring-search-down
bindkey -M vicmd 'k' history-substring-search-up
bindkey -M vicmd 'j' history-substring-search-down

# Initialize completion, updating only once per day.
# https://gist.github.com/ctechols/ca1035271ad134841284#gistcomment-2308206
autoload -Uz compinit
for dump in ~/.zcompdump(N.mh+24); do
  compinit
  compdump  # Update timestamp, even if unchanged.
done
compinit -C

# Nicer completion interface.
zstyle ':completion:*' list-colors ''
zstyle ':completion:*' menu select
setopt complete_in_word
setopt always_to_end
unsetopt list_ambiguous  # Show menu immediately when ambiguous.
# Case-insensitive partial word and substring completion.
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}' 'm:{a-zA-Z}={A-Za-z}' 'r:|[._-]=** r:|=**' 'l:|=* r:|=*'
zstyle ':completion:*' completer _expand _complete _approximate _ignored
# LaTeX junk files that nobody ever needs to see:
zstyle ':completion:*:*:*:*:*files' ignored-patterns \
    '*.aux' '*.bbl' '*.blg' '*.synctex.gz' '*.toc'
# Exclude Python bytecode cruft.
zstyle ':completion:*:*:*:*:*files' ignored-patterns \
    '*.pyc' '*.pyo' '__pycache__'
# Also exclude .pdf and .log files as well as revision.tex (generated by
# pdflatex-makefile) when attempting to edit text files:
zstyle ':completion:*:*:(mvim|vim|gvim):*:*files' ignored-patterns \
    '*.aux' '*.bbl' '*.blg' '*.synctex.gz' '*.toc' \
    '*.pyc' '*.pyo' '__pycache__' \
    '*.log' '*.pdf' '*.out' 'revision.tex' '*.thm' \
    '*.nav' '*.snm' '*.vrb' '*.fls' '*.xdv' '*.fdb_latexmk'
# For `skim` alias, only show PDFs.
zstyle ':completion:*:*:skim:*:*' file-patterns \
    '*.pdf:pdf-files' '%p:all-files'
# `kill` completion.
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#) ([0-9a-z-]#)*=01;34=0=01'
zstyle ':completion:*:*:*:*:processes' command "ps -u `whoami` -o pid,user,comm -w -w"

# Do not correct mv and cp arguments (since I often create files close to
# existing filenames).
alias mv='nocorrect mv'
alias cp='nocorrect cp'

# Color `ls` output.
if ls --color -d . &>/dev/null 2>&1 ; then
    # GNU
    alias ls='ls --color=tty'
else
    # BSD
    alias ls='ls -G'
fi

# Terminal.app cwd restore.
if [[ "$TERM_PROGRAM" == "Apple_Terminal" ]]; then
    terminal_update() {
        printf '\e]7;%s\a' "file://$HOST${PWD// /%20}"
    }
    autoload add-zsh-hook
    add-zsh-hook precmd terminal_update
    terminal_update
fi

# Directory navigation.
setopt auto_pushd
setopt pushd_ignore_dups
setopt auto_cd

# Report long-running commands.
export REPORTTIME=5

# Typos.
alias sl=ls

# Disable that godforsaken bell when tab-completing.
setopt no_list_beep

# Auto-complete SSH hosts from ~/.config/hosts.
# https://www.zsh.org/mla/users/2015/msg00467.html
zstyle -e ':completion:*:*:ssh:*:my-accounts' users-hosts \
	'[[ -f ~/.ssh/config && $key = hosts ]] && key=my_hosts reply=()'

# Autocomplete z like cd.
compdef __zoxide_z=cd

# Workaround for: https://github.com/ghostty-org/ghostty/discussions/10288
if [[ $TERM_PROGRAM == ghostty ]]; then
  _ghostty_clear_scrollback() {
    zle .clear-screen
    zle -R
    builtin printf '\e[3J'
  }
  zle -N clear-screen _ghostty_clear_scrollback
fi
