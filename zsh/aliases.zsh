# Functions and aliases.

# cl (change and list): change directory, then list directories
function cl() { builtin cd "$@" && ls; }

# Do the same thing in case cd is used.
function cd() { builtin cd "$@" && ls; }

# List directories after clearing console
alias clear="clear && ls"

# ---Useful git shortcuts---

# git rebase
alias rebase="git fetch upstream && (git rebase upstream/main || git rebase upstream/master)"

# Amend a commit with changes to tracked files, then push.
# --force-with-lease refuses to overwrite commits you have not fetched.
alias amend="git add -u && git commit --amend && git push --force-with-lease"

# rebase --continue
alias rcontinue="git add -u && git rebase --continue"

# Update language toolchains. Edit to match what is installed.
# alias dev-update="rustup update; uv self update; npm update; pi update && pi update --extensions"
