# shellcheck shell=bash
# The installer modules, for lib/configs.sh. Source this file.
#
# A block module puts a marked block in a file of the user. The block points
# to the fragments that the module installs in MBC_DIR. Its body is the file
# BLOCK_DIR/block.in in the repo, where BLOCK_DIR is the module name. The
# engine replaces @MBC_DIR@, @TARGET@ (the file of the user), and @SSH_KEY@.
# A module can define prepare_NAME, which runs with the target file before the
# block is set.
#
# Each line: name|setting of the target file|top or bottom|comment mark|mode
BLOCK_MODULES='zsh|ZSHRC|bottom|#|644
git|GITCONFIG|top|#|644
vim|VIMRC|top|"|644
tmux|TMUX_CONF|top|#|644
ssh|SSH_CONFIG|top|#|600'

# The modules that are not block modules yet.
OTHER_MODULES="ssh-agent ghostty zed vscode skills"

# block_names: the name of each block module, one on each line.
block_names() { printf '%s\n' "$BLOCK_MODULES" | cut -d'|' -f1; }

# known_modules: each module on one line, separated by spaces.
known_modules() { printf '%s %s' "$(block_names | tr '\n' ' ' | sed 's/ $//')" "$OTHER_MODULES"; }
