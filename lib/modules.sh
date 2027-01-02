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

# An app module copies an app config to the target if no file exists. The
# installer does not change the file after that. Each line: name|setting of
# the target file|the file in the repo. A module can define skip_app_NAME, which
# runs with the target file and returns 0 to skip the module.
APP_MODULES='ghostty|GHOSTTY_CONFIG|apps/ghostty/config.ghostty
zed|ZED_SETTINGS|apps/zed/settings.json
vscode|VSCODE_SETTINGS|apps/vscode/settings.json'

# A link module links each item of the repo folder NAME into each folder of a
# setting (folders separated by colons). An item is a folder that has the file
# in the marker field. Each line: name|setting of the folders|noun of an item|
# marker file|title of the section
LINK_MODULES='skills|SKILL_DIRS|skill|SKILL.md|Agent skills'

# ssh-agent installs no file. The zsh module loads zsh/ssh-agent.zsh when
# the module is in the list (MBC_MODULES in settings.zsh).
OTHER_MODULES="ssh-agent"

# Help for the module question of setup.sh, in the order of the question. Each
# line: name|help|the command of the app|the name of the app in /Applications.
# The last two fields are only for an app module. They make the hint "found on
# this machine".
# shellcheck disable=SC2034 # Read by setup.sh.
MODULE_INFO='zsh|Shell options, aliases, the prompt, and the zsh plugins.||
git|Shared git settings.||
vim|Shared vim settings.||
tmux|Shared tmux settings and the status bar.||
ssh|GitHub key settings for ssh.||
ssh-agent|One ssh-agent for all shells. For a Mac that you SSH into, not a desktop that has its own agent.||
ghostty|Copy the Ghostty config if none exists.|ghostty|Ghostty
zed|Copy the Zed settings if none exist.|zed|Zed
vscode|Copy the VS Code settings if none exist.|code|Visual Studio Code
skills|Link the agent skills into SKILL_DIRS.||'

# block_names, app_names, link_names: the name of each module, one on each line.
block_names() { printf '%s\n' "$BLOCK_MODULES" | cut -d'|' -f1; }
app_names() { printf '%s\n' "$APP_MODULES" | cut -d'|' -f1; }
link_names() { printf '%s\n' "$LINK_MODULES" | cut -d'|' -f1; }

# known_modules: each module, separated by spaces.
known_modules() {
  printf '%s' "$(block_names | tr '\n' ' ')$OTHER_MODULES $(app_names | tr '\n' ' ')$(link_names | tr '\n' ' ')" | sed 's/ $//'
}
