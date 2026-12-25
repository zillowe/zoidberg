#!/bin/sh
# Starts VSCodium with the flags in ${XDG_CONFIG_HOME:-~/.config}/codium-flags.conf
# (whitespace-separated, lines starting with # ignored), as the AUR's
# vscodium-bin does.
conf="${XDG_CONFIG_HOME:-$HOME/.config}/codium-flags.conf"
flags=""
if [ -r "$conf" ]; then
	flags="$(grep -v '^[[:space:]]*#' "$conf")"
fi
# shellcheck disable=SC2086 # the flags are meant to be split into words
exec /usr/lib/vscodium/bin/codium $flags "$@"
