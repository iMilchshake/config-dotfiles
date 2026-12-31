#!/usr/bin/bash

# script was iteratively developed wth heavy AI assistance. Use at your own risk. I heavily battle tested it tho.

set -euo pipefail

REPO=$(dirname "$(dirname "$(readlink -f "$0")")")
CONFIG=$HOME/.config
FONTS=$HOME/.local/share/fonts

NORDIC_URL=https://github.com/EliverLara/Nordic.git
NORDIC_COMMIT=be5bda37ba01139650e34238336e58e065d2f406
NORDIC=$HOME/.themes/Nordic
QT_THEME=Nordic-Solid   # Nordic but without weird transparency

# print the file or setting that is being changed
title() { printf '\n# %s\n' "${1/#"$HOME"/"~"}"; }
# print a single change
item()  { printf -- '- %s\n' "$*"; }

# link configs to ~/.config, existing ones are renamed to .bak
link_configs() {
  title "$CONFIG"
  mkdir -p "$CONFIG"

  local src dst new=() existing=()
  for src in "$REPO"/config/*; do
    dst=$CONFIG/${src##*/}
    [[ $(readlink "$dst") == "$src" ]] && continue
    new+=("$src")
    if [[ -e $dst || -L $dst ]]; then existing+=("$dst"); fi
  done

  if ((${#new[@]} == 0)); then
    item "unchanged"
    return
  fi

  if ((${#existing[@]})); then
    echo "These already exist and will be renamed to <name>.bak:"
    printf '  %s\n' "${existing[@]##*/}"
    read -r -p "Continue? [Y/n] " answer
    [[ ${answer:-y} == [Yy] ]] || exit 1
    for dst in "${existing[@]}"; do
      [[ ! -e $dst.bak ]] || { echo "$dst.bak already exists, aborting"; exit 1; }
    done
    for dst in "${existing[@]}"; do
      mv "$dst" "$dst.bak"
      item "moved existing ${dst##*/} to ${dst##*/}.bak"
    done
  fi

  for src in "${new[@]}"; do
    ln -s "$src" "$CONFIG/"
    item "linked ${src##*/}"
  done
}

# copy missing or changed fonts
install_fonts() {
  title "$FONTS"
  mkdir -p "$FONTS"

  local src name
  for src in "$REPO"/fonts/*/; do
    name=$(basename "$src")
    if diff -rq -x .uuid "$src" "$FONTS/$name" &>/dev/null; then
      item "$name unchanged"
    else
      cp -rT "$src" "$FONTS/$name"
      item "copied $name"
    fi
  done
  fc-cache
}

# create file from stdin, unless it already exists
create() {
  title "$1"
  if [[ -e $1 ]]; then
    item "already exists, skipped"
  else
    cat > "$1"
    item "created"
  fi
}

# set a GTK setting using gsettings
gset() {
  if [[ $(gsettings get org.gnome.desktop.interface "$1") == "'$2'" ]]; then
    item "$1 = $2 (unchanged)"
  else
    gsettings set org.gnome.desktop.interface "$1" "$2"
    item "set $1 = $2"
  fi
}

# set a GTK setting in ~/.xsettingsd (for i3)
xsettingsd_set() {
  local file=$HOME/.xsettingsd
  if grep -qsxF "$1 \"$2\"" "$file"; then
    item "$1 = $2 (unchanged)"
  else
    touch "$file"
    sed -i -e "\|^$1 |d" -e '$a\' "$file"   # drop the old value, end with a newline
    echo "$1 \"$2\"" >> "$file"
    item "set $1 = $2"
  fi
}

# install and apply the Nordic theme for Qt, KDE and GTK apps
setup_themes() {
  title "packages"
  local missing
  missing=$(pacman -T git kvantum kvantum-qt5 kconfig breeze-icons xdg-desktop-portal-gtk) || true
  if [[ -z $missing ]]; then
    item "all installed"
  else
    item "missing:" $missing
    item "sudo is needed to install them with pacman"
    sudo pacman -S --needed $missing
  fi

  title "$NORDIC"
  if [[ $(git -C "$NORDIC" rev-parse HEAD 2>/dev/null) == "$NORDIC_COMMIT" ]]; then
    item "unchanged"
  else
    git init -q "$NORDIC"
    git -C "$NORDIC" fetch -q --depth=1 "$NORDIC_URL" "$NORDIC_COMMIT"
    git -C "$NORDIC" checkout -q FETCH_HEAD
    item "downloaded Nordic theme"
  fi

  # Qt apps
  title "$CONFIG/Kvantum/kvantum.kvconfig"
  mkdir -p "$CONFIG/Kvantum"
  [[ -d $CONFIG/Kvantum/$QT_THEME ]] || ln -sfn "$NORDIC/kde/kvantum/$QT_THEME" "$CONFIG/Kvantum/"
  if grep -qsx "theme=$QT_THEME" "$CONFIG/Kvantum/kvantum.kvconfig"; then
    item "theme = $QT_THEME (unchanged)"
  else
    printf '[General]\ntheme=%s\n' "$QT_THEME" > "$CONFIG/Kvantum/kvantum.kvconfig"
    item "set theme = $QT_THEME"
  fi

  # KDE apps ignore Kvantum's colors and default to a light scheme outside Plasma
  title "$CONFIG/kdeglobals"
  mkdir -p "$HOME/.local/share/color-schemes"
  ln -sf "$NORDIC/kde/colorschemes/Nordic.colors" "$HOME/.local/share/color-schemes/"
  if [[ $(kreadconfig6 --file kdeglobals --group UiSettings --key ColorScheme) == Nordic ]]; then
    item "ColorScheme = Nordic (unchanged)"
  else
    kwriteconfig6 --file kdeglobals --group UiSettings --key ColorScheme Nordic
    item "set ColorScheme = Nordic"
  fi

  # GTK apps
  title "gsettings org.gnome.desktop.interface"
  gset gtk-theme Nordic
  gset icon-theme breeze-dark
  gset color-scheme prefer-dark

  # i3 only, Hyprland uses gsettings and hyprland.lua
  title "$HOME/.xsettingsd"
  xsettingsd_set Net/ThemeName Nordic
  xsettingsd_set Net/IconThemeName breeze-dark
  create "$HOME/.xprofile" << 'EOF'
export QT_STYLE_OVERRIDE=kvantum
export EDITOR=nvim
export VISUAL=nvim
EOF
}

# copy a file from the repo to the same path under /, existing ones are kept as <name>.~N~
install_system_file() {
  title "$1"
  if cmp -s "$REPO$1" "$1"; then
    item "unchanged"
  else
    item "sudo is needed to install it, an existing one is kept as ${1##*/}.~N~"
    sudo install -Dm644 --backup=numbered "$REPO$1" "$1"
    item "installed"
  fi
}

# greetd does not read ~/.xprofile, so link ~/.profile to it, unless one exists
link_profile() {
  title "$HOME/.profile"
  if [[ $(readlink "$HOME/.profile") == .xprofile ]]; then
    item "unchanged"
  elif [[ -e $HOME/.profile || -L $HOME/.profile ]]; then
    item "already exists, skipped"
  else
    ln -s .xprofile "$HOME/.profile"
    item "linked to .xprofile"
  fi
}

# install the greetd config and TTY session, only if tuigreet is installed (it's optional)
setup_greetd() {
  if ! pacman -T greetd greetd-tuigreet > /dev/null; then
    title "greetd"
    item "greetd / tuigreet not installed, skipped"
    return
  fi

  # changes take effect after a reboot
  install_system_file /usr/local/share/wayland-sessions/tty.desktop
  install_system_file /etc/greetd/config.toml
  install_system_file /etc/pam.d/greetd
  link_profile

  if ! systemctl is-enabled -q greetd 2>/dev/null; then
    item "greetd is not enabled, run: sudo systemctl enable --force greetd"
  fi
}

link_configs
install_fonts
setup_themes
setup_greetd
