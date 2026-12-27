# macOS settings.

# Homebrew on PATH, as brew shellenv does, with no process.
# MBC_BREW_PREFIXES replaces the list of prefixes. The tests use it.
if [[ -z ${HOMEBREW_PREFIX:-} ]]; then
  for _mbc_prefix in ${=MBC_BREW_PREFIXES:-/opt/homebrew /usr/local}; do
    if [[ -x $_mbc_prefix/bin/brew ]]; then
      export HOMEBREW_PREFIX=$_mbc_prefix
      break
    fi
  done
  unset _mbc_prefix
fi
if [[ -n ${HOMEBREW_PREFIX:-} ]]; then
  export HOMEBREW_CELLAR=$HOMEBREW_PREFIX/Cellar
  if [[ -d $HOMEBREW_PREFIX/Homebrew ]]; then
    export HOMEBREW_REPOSITORY=$HOMEBREW_PREFIX/Homebrew
  else
    export HOMEBREW_REPOSITORY=$HOMEBREW_PREFIX
  fi
  # exports.zsh made path unique, so this moves an existing entry to the front.
  path=($HOMEBREW_PREFIX/bin $HOMEBREW_PREFIX/sbin $path)
  fpath=($HOMEBREW_PREFIX/share/zsh/site-functions $fpath)
  [[ -z ${MANPATH-} ]] || export MANPATH=":${MANPATH#:}"
  export INFOPATH=$HOMEBREW_PREFIX/share/info:${INFOPATH:-}
fi

# Upgrade these casks with brew upgrade, though they update themselves.
export HOMEBREW_UPGRADE_GREEDY_CASKS="firefox"

# Update Homebrew packages and uv with all uv tools.
function update() {
  if (( $+commands[brew] )); then
    brew update && brew upgrade -y && brew cleanup
  fi
  if (( $+commands[uv] )); then
    # uv self update works only for the standalone installer. A uv from
    # Homebrew updates with brew upgrade and prints an error here.
    uv self update
    uv tool upgrade --all
  fi
}
