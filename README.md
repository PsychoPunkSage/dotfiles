# Dotfiles

Personal Linux desktop config, based on [JaKooLit's Hyprland-Dots](https://github.com/JaKooLit),
managed with [GNU Stow](https://www.gnu.org/software/stow/).

## Layout

Each top-level directory is a stow package that mirrors `$HOME`. Stowing a
package symlinks its contents into place:

```
tmux/.config/tmux/   ->  ~/.config/tmux
zsh/.zshrc           ->  ~/.zshrc
```

| Package | Links to |
|---------|----------|
| `bash` | `~/.bashrc` |
| `zsh` | `~/.zshrc` |
| `ghostty` | `~/.config/ghostty` |
| `hypr` | `~/.config/hypr` |
| `kitty` | `~/.config/kitty` |
| `mc` | `~/.config/mc`, `~/.local/share/mc/skins` |
| `nvim` | `~/.config/nvim` |
| `starship` | `~/.config/starship` |
| `tmux` | `~/.config/tmux` |
| `waybar` | `~/.config/waybar` |

Not stow packages:

- `firefox/`: `userChrome.css`, copied into the Firefox profile (see below).
- `scripts/`: standalone helper scripts.

## Setup on a new machine

```sh
sudo apt install stow
git clone git@github.com:PsychoPunkSage/dotfiles.git ~/dotfiles
cd ~/dotfiles
make all
```

Stow refuses to overwrite real files. If `~/.zshrc` or `~/.config/<tool>`
already exists, move it aside first, or run `stow --adopt <pkg>` to pull the
existing file into the repo and then `git diff` / `git checkout` to choose
which version to keep.

## Make targets

```
make all        # stow every package and copy firefox userChrome.css
make <pkg>      # stow one package, e.g. make tmux
make restow     # re-link all packages (after adding/removing files)
make unstow     # remove all symlinks this repo created
make status     # show which package links are in place
make firefox    # copy firefox/userChrome.css into the live profile
```

## Adding a new config

```sh
mkdir -p ~/dotfiles/foo/.config
mv ~/.config/foo ~/dotfiles/foo/.config/
cd ~/dotfiles && stow foo
```

Then add `foo` to `PACKAGES` in the `Makefile`.

## Prerequisites

- **Ghostty**: install the [Ghostty](https://ghostty.org) terminal emulator.
- **tmux**: install `tmux`, then [TPM](https://github.com/tmux-plugins/tpm),
  and press `prefix + I` inside tmux to fetch the plugins listed in
  `tmux.conf`. The `prefix + w` session switcher needs
  [fzf](https://github.com/junegunn/fzf).
- **Neovim**: install a recent Neovim. Plugins are managed by
  [lazy.nvim](https://github.com/folke/lazy.nvim) and bootstrap on first
  launch from `lazy-lock.json`.
- **Hyprland**: install Hyprland and the JaKooLit dependency stack (see
  `hypr/.config/hypr/initial-boot.sh`). This repo does not automate that.
- **Firefox**: `firefox/userChrome.css` moves the tab strip and address bar
  to the bottom of the window. The profile lives outside `~/.config`, and
  the snap sandbox won't follow a symlink into hidden dirs, so `make firefox`
  **copies** the file into `<profile>/chrome/userChrome.css` and sets
  `toolkit.legacyUserProfileCustomizations.stylesheets = true` in
  `<profile>/user.js`. Re-run it after editing the CSS, then fully restart
  Firefox.
