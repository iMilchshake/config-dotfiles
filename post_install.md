these are various steps i perform on a clean setup. I dont guarantee that they are correct / optimal, but they work for my i3-wm setup.

# setting x11 keyboard layout (eu)
`sudo localectl --no-convert set-x11-keymap eu`

# setting x11 flat mouse profile
create `/etc/X11/xorg.conf.d/50-mouse-acceleration.conf`
```
# use this only with libinput!
# if xinput list-props <your-id> returns any libinput prefixes, ur running libinput
# if ur not running libinput use :
# Section "InputClass"
#	Identifier "My Mouse"
#	MatchIsPointer "yes"
#	Option "AccelerationProfile" "-1"
#	Option "AccelerationScheme" "none"
#	Option "AccelSpeed" "-1"
# EndSection
Section "InputClass"
	Identifier "My Mouse"
	Driver "libinput"
	MatchIsPointer "yes"
	Option "AccelProfile" "flat"
	Option "AccelSpeed" "0"
EndSection
```

# setting fish shell as default 
easy approach is to just run `exec fish` in `.bashrc`

