# Ghostty

The `ghostty` module adds a marked block to `~/.config/ghostty/config.ghostty` (`GHOSTTY_CONFIG`). The block includes the settings of the repo with `config-file`, in this order:

1. `shared.ghostty`: the settings for each OS.
2. `darwin.ghostty` on a Mac, or `linux.ghostty` on Linux.
3. `?auto/theme.ghostty`: the theme file that Ghostty writes. Setup does not write it.
4. `?config.local`: your own settings.

The installer copies the three fragments to `~/.config/mbconfigs/ghostty/` and replaces them on each run. Ghostty loads an included file after the file that names it, and the last value wins. So `config.local` wins over the repo. Put your own settings in `~/.config/ghostty/config.local`. Setup never writes to it, except in the one case below.

A line in `config.ghostty` outside the block loses to the repo. Setup warns about such a line. Move it to `config.local`.

## Old files

Two old files hold lines that the repo now overrides. Setup retires them when the module installs, and shows the step first (`./setup.sh doctor --diff`):

- `config`, the older file name. Ghostty reads it before `config.ghostty`.
- A `config.ghostty` with no block. The old installer copied the whole repo file.

Setup compares the setting lines of the file with the repo. It puts the lines that the repo lacks in `config.local`, and makes no `config.local` if there are none. The old file goes to `~/.config/mbconfigs/backups/`. A `config.ghostty` keeps only the block. If a `config.local` exists, setup changes nothing and shows the lines. Add them to `config.local` or delete them, then run setup again.

## Change the repo settings

Edit `shared.ghostty` for a setting on each OS, or `darwin.ghostty` or `linux.ghostty` for one OS. Run `./setup.sh update` on each machine.
