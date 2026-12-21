#!/usr/bin/env bash

# SYNC your WordPress Database between environments
#
# Please have a look at ./wp-sync-deploy.config.example.php to see all required options
#
# COMMANDS:
#
# Sync the database from your production or staging server:
# `vendor/bin/wp-sync-deploy sync [production|staging]`
#
# Sync your local database to the staging server:
# `vendor/bin/wp-sync-deploy sync staging push`
#

# The directory relative to the script
SCRIPT_DIR=$(dirname "$(realpath "$0")")

# Source files
source "$SCRIPT_DIR/lib/functions.sh"

# Will be displayed on invalid arguments
USAGE_MESSAGE="Usage: https://github.com/hirasso/wp-sync-deploy#synchronise-the-database-between-environments

vendor/bin/wp-sync-deploy sync [production|staging] [push|backup]"

source "$SCRIPT_DIR/lib/bootstrap.sh"

SYNC_MODE="pull"
[[ -n "${2:-}" && "$2" != --* ]] && SYNC_MODE="$2"

if [[ "$SYNC_MODE" == pull || "$SYNC_MODE" == push ]]; then
  runPrepare sync
fi

case $SYNC_MODE in

pull)
  pullDatabase
  ;;
push)
  pushDatabase
  ;;
backup)
  backupDatabase
  ;;
*)
  logError "$USAGE_MESSAGE"
  ;;

esac

logLine
