# Linux Dotfiles

Forever "work-in-progress" collection of my linux dotfiles.

Hyprland is the main setup. The i3 configs still work (hopefully) on all devices.

### Installation
Clone this repo, then run `install_packages.sh` and `setup.sh`. Both are designed to be re-run any time. 

For post installation tips check out `post_install.md`. Descriptions for packages can be found in `packages.md` (if i remember to update it xd).

### Per-device settings
One shared config for all devices. Optional files named after the hostname hold the differences:
- `config/hypr/hosts/<hostname>.lua`: `scale`, `max_volume` (`"1.0"` = 100%, default cap is 150%), `wallpaper_dir` and monitor layouts (`layouts`, `default`)
- `config/i3/hosts/<hostname>.conf`

`DOTFILES_HOST` overrides the hostname, but only for Hyprland.

### Adding a config
Move `~/.config/<app>` to `config/<app>` and rerun `scripts/setup.sh`.

### Login screen
`setup.sh` sets up greetd with tuigreet if both packages are installed. Press F3 to pick the session (Hyprland, i3, TTY).

Files in `etc/` and `usr/` are copied instead of linked, so rerun `setup.sh` after changing them.

To go back to another login manager: `sudo systemctl enable --force <other>` and reboot.
