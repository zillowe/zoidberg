#!/bin/sh
# Starts Helium through upstream's wrapper, with the flags in
# /etc/helium-flags.conf and ${XDG_CONFIG_HOME:-~/.config}/helium-flags.conf
# (whitespace-separated, lines starting with # ignored), as Arch Linux's
# Chromium reads chromium-flags.conf. On Wayland Helium runs as a native
# Wayland client (--ozone-platform-hint=auto), elsewhere on X11.
conf="${XDG_CONFIG_HOME:-$HOME/.config}/helium-flags.conf"
flags=""
for file in /etc/helium-flags.conf "$conf"; do
	if [ -r "$file" ]; then
		flags="$flags $(grep -v '^[[:space:]]*#' "$file")"
	fi
done
# shellcheck disable=SC2086 # the flags are meant to be split into words
exec /opt/helium/helium-wrapper --ozone-platform-hint=auto $flags "$@"
