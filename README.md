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
          grim slurp satty wl-clipboard hyprpicker gnome-keyring swaync quickshell
```

- `awww`: wallpaper daemon (formerly swww)
- `quickshell`: wallpaper carousel (`mod+w`)
- `grim` + `slurp` + `hyprpicker` + `satty`: screenshots (freeze, select, annotate)
- `hyprpolkitagent`: password prompts for programs that need root
- `swaync`: notifications + notification center (i3 keeps dunst)
- `gnome-keyring`: Secret Service for apps that store passwords (e.g. Eddie)
