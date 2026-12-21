#!/bin/sh
# Starts Equibop with the flags in ${XDG_CONFIG_HOME:-~/.config}/equibop-flags.conf
# (whitespace-separated, lines starting with # ignored), as the AUR's
# equibop-bin does. On Wayland Equibop runs as a native Wayland client
# (--ozone-platform-hint=auto), elsewhere on X11.
conf="${XDG_CONFIG_HOME:-$HOME/.config}/equibop-flags.conf"
flags=""
if [ -r "$conf" ]; then
	flags="$(grep -v '^[[:space:]]*#' "$conf")"
fi
# shellcheck disable=SC2086 # the flags are meant to be split into words
exec /usr/lib/equibop/equibop --ozone-platform-hint=auto $flags "$@"
