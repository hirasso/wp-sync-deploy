#!/usr/bin/env bash

# Run a command or an interactive shell on a remote server, in its root dir
#
# COMMANDS:
#
# Open an interactive shell
# `vendor/bin/wp-sync-deploy shell [production|staging]`
#
# Run a command (stdin is passed through)
# `vendor/bin/wp-sync-deploy shell [production|staging] -- <command>`

# The directory relative to the script
SCRIPT_DIR=$(dirname "$(realpath "$0")")

# Source files
source "$SCRIPT_DIR/lib/functions.sh"

# Will be displayed on invalid arguments
USAGE_MESSAGE="Usage: https://github.com/hirasso/wp-sync-deploy#run-commands-on-a-remote

vendor/bin/wp-sync-deploy shell [production|staging] [-- <command>]"

# Command mode: print only the command's output
QUIET=""
[ "${1:-}" = "--" ] || [ "${2:-}" = "--" ] && QUIET=1

source "$SCRIPT_DIR/lib/bootstrap.sh"

ARGS=("${@:2}")
if [ ${#ARGS[@]} -gt 0 ]; then
  [ "${ARGS[0]}" = "--" ] || logError "$USAGE_MESSAGE"
  ARGS=("${ARGS[@]:1}")
fi

# Keep the passed-through stdin for the command
checkRemoteRootExists </dev/null

if [ ${#ARGS[@]} -eq 0 ]; then
  $SSH_COMMAND -t "$REMOTE_SSH" "cd '$REMOTE_ROOT_DIR' && exec \"\${SHELL:-sh}\" -l"
else
  TTY_FLAG=-T
  [ -t 0 ] && [ -t 1 ] && TTY_FLAG=-t
  # Joined like ssh does, so pipes and quotes in a single argument run remotely
  $SSH_COMMAND -q $TTY_FLAG "$REMOTE_SSH" "cd '$REMOTE_ROOT_DIR' && ${ARGS[*]}"
fi
