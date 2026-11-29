# PATH and environment variables.

# Keep each PATH entry once, even if this file is sourced again.
typeset -U path

for dir in /usr/local/go/bin $HOME/go/bin $HOME/.local/bin $HOME/.cargo/bin $HOME/bin $HOME/.bin; do
  [[ -d $dir ]] && path+=($dir)
done
unset dir

export MCP_UI_VIEWER=none
