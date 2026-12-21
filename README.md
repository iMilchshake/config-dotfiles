# Linux Dotfiles

Forever "work-in-progress" collection of my linux dotfiles.

i3-wm, picom, alactritty, polybar, rofi, ...

### Installation
```sh
git clone https://github.com/iMilchshake/config-dotfiles.git ~/.dotfiles
~/.dotfiles/scripts/setup.sh   # links configs, installs fonts, optionally sets up greetd
```
Packages: `./scripts/install_packages.sh`.
For post installation tips check out `post_install.md`.

### Adding a config
```sh
mv ~/.config/<app> ~/.dotfiles/config/<app>
./scripts/setup.sh
```

### Login manager
`scripts/setup.sh` optionally sets up greetd with tuigreet (F3 selects the session). Its config is in `system/`, which is copied to `/etc` instead of linked: run the script again after changing it.
To go back: `sudo systemctl enable --force <other login manager>` and reboot.


### Hyprland
Wayland setup next to i3 (`config/hypr`, `config/waybar`). Packages on top of the i3 setup:

```sh
pacman -S hyprland hypridle hyprlock hyprpolkitagent waybar awww \
          grim slurp satty wl-clipboard hyprpicker gnome-keyring swaync quickshell \
          brightnessctl jq playerctl xdg-desktop-portal-hyprland xdg-desktop-portal-gtk \
          power-profiles-daemon
```

- `awww`: wallpaper daemon (formerly swww)
- `quickshell`: wallpaper carousel (`mod+w`) and display menu (`mod+p`)
- `grim` + `slurp` + `hyprpicker` + `satty`: screenshots (freeze, select, annotate)
- `hyprpolkitagent`: password prompts for programs that need root
- `swaync`: notifications + notification center (i3 keeps dunst)
- `xdg-desktop-portal-hyprland` + `-gtk`: screen sharing, screenshots and file pickers for apps
- `power-profiles-daemon`: power profile switcher in waybar
- `gnome-keyring`: Secret Service for apps that store passwords (e.g. Eddie), started and unlocked on login by greetd (`system/pam.d/greetd`) so KWallet does not take over

The config is shared by all machines and detects battery, sensors and GPU. Per-machine scale and monitor layouts are optional in `config/hypr/hosts/<hostname>.lua` (`DOTFILES_HOST` overrides the hostname). Wallpapers are expected in the `WALLPAPER_DIR` set in `hyprland.lua`; a host file can override it with `wallpaper_dir`. Volume is capped at 150%, or at the host's `max_volume` (`"1.0"` = 100%).
