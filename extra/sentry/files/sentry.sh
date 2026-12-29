#!/bin/sh
# Zoi updates the Sentry CLI: do not look for new versions in the background.
export SENTRY_CLI_NO_UPDATE_CHECK=1
exec /usr/bin/node /usr/lib/sentry/dist/bin.cjs "$@"
