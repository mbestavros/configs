# Load zsh-autosuggestions and zsh-syntax-highlighting if they are installed.
# A package manager installs them (see README.md). This file only loads them.
# init.zsh sources this file last, because zsh-syntax-highlighting must load
# after all other widgets.
# With MBC_PLUGINS_CHECK=1, print the names of missing plugins and load nothing.

# Print the path of plugin $1, or nothing if it is not installed.
_mbc_plugin_path() {
  local name=$1 file prefix
  # Homebrew prefixes, then Linux packages (Fedora, Debian, and Ubuntu, then Arch).
  # MBC_PLUGIN_SEARCH replaces this list. The tests use it.
  local -a dirs=(${=MBC_PLUGIN_SEARCH:-${HOMEBREW_PREFIX:-} /opt/homebrew /usr/local /home/linuxbrew/.linuxbrew})
  (( ${+MBC_PLUGIN_SEARCH} )) || dirs+=(/usr /usr/share/zsh/plugins)
  for prefix in ${(u)dirs}; do
    for file in $prefix/share/$name/$name.zsh $prefix/$name/$name.zsh; do
      [[ -r $file ]] && { print -r -- $file; return; }
    done
  done
}

if (( ${MBC_PLUGINS_CHECK:-0} )); then
  for _mbc_name in zsh-autosuggestions zsh-syntax-highlighting; do
    [[ -n $(_mbc_plugin_path $_mbc_name) ]] || print -r -- $_mbc_name
  done
else
  # Source at the top level, not in a function, so the plugins' variables stay global.
  # Skip a plugin that ~/.zshrc already loaded.
  if (( ! ${+functions[_zsh_autosuggest_start]} )); then
    _mbc_file=$(_mbc_plugin_path zsh-autosuggestions)
    [[ -n $_mbc_file ]] && source $_mbc_file
  fi
  # zsh-syntax-highlighting must be last.
  if [[ -z ${ZSH_HIGHLIGHT_VERSION:-} ]]; then
    _mbc_file=$(_mbc_plugin_path zsh-syntax-highlighting)
    [[ -n $_mbc_file ]] && source $_mbc_file
  fi
fi
unset _mbc_name _mbc_file
unfunction _mbc_plugin_path
