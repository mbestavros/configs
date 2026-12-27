# Shell options, completion, and key bindings. These replace the parts of
# oh-my-zsh that Mark uses. They are safe to load after oh-my-zsh.

# ---History---
HISTFILE=${HISTFILE:-${ZDOTDIR:-$HOME}/.zsh_history}
(( HISTSIZE >= 50000 )) || HISTSIZE=50000
(( SAVEHIST >= 10000 )) || SAVEHIST=10000
setopt extended_history share_history hist_ignore_dups hist_ignore_space
setopt hist_expire_dups_first hist_verify

# ---Directories---
setopt auto_cd auto_pushd pushd_ignore_dups pushd_minus

# ---Other options---
setopt interactive_comments long_list_jobs
unsetopt flow_control

# ---Completion---
_mbc_cache=${XDG_CACHE_HOME:-$HOME/.cache}/zsh
[[ -d $_mbc_cache ]] || mkdir -p $_mbc_cache
zmodload zsh/complist
setopt auto_menu complete_in_word always_to_end
unsetopt menu_complete
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{[:lower:][:upper:]}={[:upper:][:lower:]}' 'r:|=*' 'l:|=* r:|=*'
zstyle ':completion:*' special-dirs true
zstyle ':completion:*:cd:*' tag-order local-directories directory-stack path-directories
zstyle ':completion:*:*:kill:*:processes' list-colors '=(#b) #([0-9]#) ([0-9a-z-]#)*=01;34=0=01'
zstyle ':completion:*:*:*:*:processes' command "ps -u $USERNAME -o pid,user,comm -w -w"
zstyle ':completion:*' use-cache yes
zstyle ':completion:*' cache-path $_mbc_cache
# Skip compinit if ~/.zshrc already ran it, for example through oh-my-zsh.
# -i skips completion files that other users can write.
if (( ! ${+_comps} )); then
  autoload -Uz compinit
  compinit -i -d $_mbc_cache/zcompdump-$ZSH_VERSION
fi
unset _mbc_cache

# ---Keys---
# Emacs keys, also when EDITOR is vim.
bindkey -e
autoload -Uz up-line-or-beginning-search down-line-or-beginning-search edit-command-line
zle -N up-line-or-beginning-search
zle -N down-line-or-beginning-search
zle -N edit-command-line

# _mbc_bind WIDGET KEY...: bind each KEY that is not empty.
_mbc_bind() {
  local widget=$1 key
  shift
  for key in "$@"; do
    [[ -n $key ]] && bindkey -M emacs $key $widget
  done
}
# Up and Down search the history for lines that start with the typed text.
_mbc_bind up-line-or-beginning-search '^[[A' '^[OA' "${terminfo[kcuu1]-}"
_mbc_bind down-line-or-beginning-search '^[[B' '^[OB' "${terminfo[kcud1]-}"
_mbc_bind beginning-of-line '^[[H' '^[OH' "${terminfo[khome]-}"
_mbc_bind end-of-line '^[[F' '^[OF' "${terminfo[kend]-}"
_mbc_bind delete-char '^[[3~' "${terminfo[kdch1]-}"
_mbc_bind kill-word '^[[3;5~'
_mbc_bind up-line-or-history '^[[5~' "${terminfo[kpp]-}"
_mbc_bind down-line-or-history '^[[6~' "${terminfo[knp]-}"
_mbc_bind forward-word '^[[1;5C'
_mbc_bind backward-word '^[[1;5D'
_mbc_bind edit-command-line '^X^E'
# Space expands history references such as !!.
_mbc_bind magic-space ' '
_mbc_bind reverse-menu-complete '^[[Z' "${terminfo[kcbt]-}"
bindkey -M menuselect '^[[Z' reverse-menu-complete
unfunction _mbc_bind

# ---Colors---
if [[ $OSTYPE == darwin* ]]; then
  export LSCOLORS=${LSCOLORS:-Gxfxcxdxbxegedabagacad}
  alias ls='ls -G'
  # The colors of LSCOLORS above, for the completion lists.
  zstyle ':completion:*' list-colors 'di=1;36' 'ln=35' 'so=32' 'pi=33' 'ex=31' \
    'bd=34;46' 'cd=34;43' 'su=30;41' 'sg=30;46' 'tw=30;42' 'ow=30;43'
else
  alias ls='ls --color=auto'
  zstyle ':completion:*' list-colors ${(s.:.)LS_COLORS}
fi
alias grep='grep --color=auto'
