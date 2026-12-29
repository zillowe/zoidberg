#!/bin/sh
# Usage data and error reports go to Sentry only if the user asks for it, with
# SENTRY_CLI_NO_TELEMETRY=0. Not DO_NOT_TRACK, which the programs that sentry
# runs would see too; the user's own DO_NOT_TRACK=1 still counts.
export SENTRY_CLI_NO_TELEMETRY="${SENTRY_CLI_NO_TELEMETRY:-1}"
# Zoi updates the Sentry CLI: do not look for new versions in the background.
export SENTRY_CLI_NO_UPDATE_CHECK=1
exec /usr/bin/node /usr/lib/sentry/dist/bin.cjs "$@"
