#!/usr/bin/env bash
set -e # stop on errors
cd ~/.dotfiles

echo "Linking configs into ~/.config"
mkdir -p ~/.config
moved=""
for name in $(ls config); do
    # a real folder (not a link yet) is kept as .bak
    if [ -e ~/.config/$name ] && [ ! -L ~/.config/$name ]; then
        mv -T --backup=numbered ~/.config/$name ~/.config/$name.bak # keeps older .bak too
        moved="$moved $name"
    fi
    ln -sfn ~/.dotfiles/config/$name ~/.config/$name
done
if [ -n "$moved" ]; then
    echo "These existing configs were moved to .bak:"
    for name in $moved; do
        echo "  ~/.config/$name -> ~/.config/$name.bak"
    done
fi

echo "Installing fonts"
mkdir -p ~/.local/share/fonts
cp -r fonts/. ~/.local/share/fonts
fc-cache -f

read -p "Use greetd as login manager (replaces the current one)? [y/N] " answer
if [ "$answer" = y ]; then
    sudo pacman -S --needed greetd greetd-tuigreet gnome-keyring
    sudo install -Dm644 system/greetd/config.toml /etc/greetd/config.toml
    sudo install -Dm644 system/pam.d/greetd /etc/pam.d/greetd # unlocks gnome-keyring on login
    [ -e ~/.profile ] || ln -sf .xprofile ~/.profile # greetd doesn't read ~/.xprofile
    sudo systemctl enable --force greetd
    echo "Reboot to switch to greetd"
fi
