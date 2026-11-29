# macOS settings.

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
