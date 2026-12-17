# Linux Dotfiles

Forever "work-in-progress" collection of my linux dotfiles.

i3-wm, picom, alactritty, polybar, rofi, ...

### Installation
For installation check out `scripts/setup.sh` and `./scripts/install_packages.sh`.
For post installation tips check out `post_install.md`.

### Adding a config
```sh
mv ~/.config/<app> ~/.dotfiles/config/<app>
./scripts/setup.sh   # choose [k]eep
```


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
- `gnome-keyring`: Secret Service for apps that store passwords (e.g. Eddie)

The config is shared by all machines and detects battery, sensors and GPU. Per-machine scale and monitor layouts are optional in `config/hypr/hosts/<hostname>.lua` (`DOTFILES_HOST` overrides the hostname). Wallpapers are expected in the `WALLPAPER_DIR` set in `hyprland.lua`; a host file can override it with `wallpaper_dir`. Volume is capped at 150%, or at the host's `max_volume` (`"1.0"` = 100%).
