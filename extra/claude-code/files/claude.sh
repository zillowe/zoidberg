#!/bin/sh
# Zoi installs and updates Claude Code: turn off its own update paths
# (`claude update`, `claude install` and the background updater) and its
# check for the native installer's layout (~/.local/bin/claude), as Arch
# Linux's AUR package does.
export DISABLE_UPDATES=1
export DISABLE_INSTALLATION_CHECKS=1
exec /opt/claude-code/bin/claude "$@"
