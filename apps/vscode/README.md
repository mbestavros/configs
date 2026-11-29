# VS Code

VS Code reads its user settings from:

- macOS: `~/Library/Application Support/Code/User/settings.json`
- Linux: `~/.config/Code/User/settings.json`

`install.sh --modules vscode` copies `settings.json` there if no file exists. Use `--force` to replace an existing file. The installer saves a backup first.
