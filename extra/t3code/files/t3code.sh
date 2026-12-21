#!/bin/sh
# Starts T3 Code with the flags in ${XDG_CONFIG_HOME:-~/.config}/t3code-flags.conf
# (whitespace-separated, lines starting with # ignored). On Wayland T3 Code
# runs as a native Wayland client (--ozone-platform-hint=auto), elsewhere
# on X11.
conf="${XDG_CONFIG_HOME:-$HOME/.config}/t3code-flags.conf"
flags=""
if [ -r "$conf" ]; then
	flags="$(grep -v '^[[:space:]]*#' "$conf")"
fi
# shellcheck disable=SC2086 # the flags are meant to be split into words
exec /usr/lib/t3code/t3code --ozone-platform-hint=auto $flags "$@"
