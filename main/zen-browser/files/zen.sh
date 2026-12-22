#!/bin/sh
# Starts Zen Browser, with the flags listed in zen-flags.conf in the user's
# configuration directory first (whitespace-separated, any number per line;
# "#" starts a comment), as the AUR's zen-browser packages do. Zen runs as
# a native Wayland client under Wayland and on X11 elsewhere.
flags_file="${XDG_CONFIG_HOME:-$HOME/.config}/zen-flags.conf"
if [ -r "$flags_file" ]; then
	set -f
	# shellcheck disable=SC2046
	set -- $(sed -e 's/#.*//' "$flags_file") "$@"
	set +f
fi
exec /usr/lib/zen/zen "$@"
