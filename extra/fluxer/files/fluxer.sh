#!/bin/sh
# Starts Fluxer with the flags in ${XDG_CONFIG_HOME:-~/.config}/fluxer-flags.conf
# (whitespace-separated, lines starting with # ignored). On Wayland Fluxer
# runs as a native Wayland client (--ozone-platform-hint=auto), elsewhere
# on X11.
conf="${XDG_CONFIG_HOME:-$HOME/.config}/fluxer-flags.conf"
flags=""
if [ -r "$conf" ]; then
	flags="$(grep -v '^[[:space:]]*#' "$conf")"
fi
# shellcheck disable=SC2086 # the flags are meant to be split into words
exec /usr/lib/fluxer/fluxer --ozone-platform-hint=auto $flags "$@"
