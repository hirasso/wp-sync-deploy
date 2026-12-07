#!/usr/bin/env bash

# DEPLOY your WordPress core, theme and plugins to staging or production
#
# Please have a look at ./wp-sync-deploy.config.example.php to see all required options
#
# COMMANDS:
#
# Deploy to production or staging
# `vendor/bin/wp-sync-deploy deploy [production|staging]`
#
# Preview the deploy (dry run)
# `vendor/bin/wp-sync-deploy deploy [production|staging] --dry-run`
#
# Deploy to every configured remote, staging first
# `vendor/bin/wp-sync-deploy deploy all`

# The directory relative to the script
SCRIPT_DIR=$(dirname "$(realpath "$0")")

# Source files
source "$SCRIPT_DIR/lib/functions.sh"

# Will be displayed on invalid arguments
USAGE_MESSAGE="Usage: https://github.com/hirasso/wp-sync-deploy#deploy-your-local-files-to-remote-environments

vendor/bin/wp-sync-deploy deploy [production|staging|all] [--dry-run] [--yes]"

# Deploy to every configured remote, staging first. Stops at the first failure, so a broken deploy never reaches production
if [[ "${1:-}" == "all" ]]; then
    shift
    loadConfigFile "$@"
    for REMOTE_ENV in $(getConfiguredRemotes); do
        log "🌐 ${BOLD}deploy $REMOTE_ENV${NORMAL}"
        "$SCRIPT_DIR/deploy.sh" "$REMOTE_ENV" "$@" || exit
    done
    exit 0
fi

source "$SCRIPT_DIR/lib/bootstrap.sh"

# Construct the directories to deploy from the provided env variables
DEPLOY_PATHS="$WP_CORE_DIR $WP_CONTENT_DIR/plugins $WP_CONTENT_DIR/themes"
# Add /mu-plugins to the deploy dirs if it exists
test -d "$LOCAL_ROOT_DIR/$WP_CONTENT_DIR/mu-plugins" && DEPLOY_PATHS="$DEPLOY_PATHS $WP_CONTENT_DIR/mu-plugins"
# Add /languages to the deploy dirs if it exists
test -d "$LOCAL_ROOT_DIR/$WP_CONTENT_DIR/languages" && DEPLOY_PATHS="$DEPLOY_PATHS $WP_CONTENT_DIR/languages"
# Add $ADDITIONAL_DIRS to the end if defined
[ ! -z "${ADDITIONAL_DIRS+x}" ] && DEPLOY_PATHS="$DEPLOY_PATHS $ADDITIONAL_DIRS"

# Parse flags
DEPLOY_MODE="run"
SKIP_CONFIRM=false
for arg in "${@:2}"; do
    case $arg in
    --dry-run) DEPLOY_MODE="dry" ;;
    --yes) SKIP_CONFIRM=true ;;
    --*) ;;
    run) logError "The ${RED}run${NC} argument has been removed. Deploys are live by default, use ${GREEN}--dry-run${NC} for a preview" ;;
    *) logError "$USAGE_MESSAGE" ;;
    esac
done

# Perform checks before proceeding
case $DEPLOY_STRATEGY in

risky)
  validateProductionBranch
  checkGitState
  checkRemoteRootExists
  ;;

conservative)
  validateProductionBranch
  checkGitState
  checkRemoteRootExists
  checkIsDeploymentAllowed
  checkCommandLinePHPVersions
  checkWebFacingPHPVersions
  checkDeployPaths
  ;;

esac

checkWPVersions
checkExtensionVersions
checkVendorDevPackages

logSuccess "All checks successful! Proceeding ..."
logLine

# Add the favicon.ico in the public dir if it exists.
# Doing that after `checkDeployPaths` as it doesn't require an existence check.
test -f "$LOCAL_WEB_ROOT/favicon.ico" && DEPLOY_PATHS="$DEPLOY_PATHS $PUBLIC_DIR/favicon.ico"

# Protect the direct children of every implied parent directory from --delete,
# so undeployed files like $PUBLIC_DIR/wp-config.php, $PUBLIC_DIR/index.php or
# $WP_CONTENT_DIR/uploads can never be removed. Required for openrsync, and a
# sane safety net for GNU rsync too.
# @see buildProtectFilters() in lib/functions.sh
IFS=$'\n' read -r -d '' -a PROTECT_FILTERS < <(buildProtectFilters "$DEPLOY_PATHS" && printf '\0')

addGitattributesIgnores

# Build the vendor dir without dev dependencies if composer is configured
if [ -n "${COMPOSER_DIR+x}" ]; then
  buildVendor
  # Don't deploy the local vendor dir as part of another deploy path
  isInsideDeployPaths "$VENDOR_DIR" "$DEPLOY_PATHS" && PROTECT_FILTERS+=("--exclude=/$VENDOR_DIR/")
  logLine
fi

prepareSnapshot

case $DEPLOY_MODE in

dry)
  log "🚀 ${GREEN}${BOLD}[ DRY-RUN ]${NORMAL}${NC} Deploying to $PRETTY_REMOTE_ENV ..."

  # stderr, like log(), so it stays in order when stdout and stderr are read separately (e.g. by composer)
  echo >&2
  # Execute rsync from $LOCAL_ROOT_DIR in a subshell to make sure we are staying in the current pwd
  (
    cd "$LOCAL_ROOT_DIR"
    "$RSYNC_BIN" --dry-run -avz --no-g --no-o --delete --relative \
      --chmod=Du=rwx,Dg=rx,Do=rx,Fu=rw,Fg=r,Fo=r \
      -e "$SSH_COMMAND" \
      "${PROTECT_FILTERS[@]}" \
      --filter="merge $IGNORE_FILE" \
      $DEPLOY_PATHS "$REMOTE_SSH:$REMOTE_ROOT_DIR"
  ) 2>&1 | tee "$RSYNC_LOG"
  logLine
  if [ -n "${COMPOSER_DIR+x}" ]; then
    log "📦 ${GREEN}${BOLD}[ DRY-RUN ]${NORMAL}${NC} Deploying $VENDOR_DIR ..."
    echo >&2
    deployVendor --dry-run 2>&1 | tee "$VENDOR_RSYNC_LOG"
    logLine
  fi
  [ -n "$SNAPSHOT_DIR" ] && log "📸 Would take a snapshot at ${BLUE}$PRETTY_SNAPSHOT_DIR${NC}"
  log "🔥 Would clear the cache at $PRETTY_REMOTE_ENV"
  log "🌍 Would run a smoke test at $PRETTY_REMOTE_ENV"

  logLine
  logSuccess "${GREEN}${BOLD}[ DRY-RUN ]${NORMAL}${NC} Deploy preview to $PRETTY_REMOTE_ENV completed"
  logLeftovers
  logDryRunSummary
  ;;

run)

  case $DEPLOY_STRATEGY in

  conservative)
    # Confirm the deployment if the deploy strategy is conservative
    if [[ "$SKIP_CONFIRM" != true ]]; then
      log "🚀 Would you really like to deploy to $PRETTY_REMOTE_HOST?"
      read -r -p " [y/n] " PROMPT_RESPONSE

      # Exit if not confirmed
      [[ "$PROMPT_RESPONSE" != "y" ]] && exit 1
    fi
    ;;

  esac

  createSnapshot
  IFS=$'\n' read -r -d '' -a SNAPSHOT_ARGS < <(snapshotRsyncArgs "${SNAPSHOT_LOG:-}" && printf '\0') || true

  log "🚀 ${GREEN}${BOLD}[ LIVE ]${NORMAL}${NC} Deploying to $PRETTY_REMOTE_ENV ..."

  # stderr, like log(), so it stays in order when stdout and stderr are read separately (e.g. by composer)
  echo >&2
  # Execute rsync from $LOCAL_ROOT_DIR in a subshell to make sure we are staying in the current pwd
  (
    cd "$LOCAL_ROOT_DIR"
    "$RSYNC_BIN" -avz --no-g --no-o --delete --relative \
      --chmod=Du=rwx,Dg=rx,Do=rx,Fu=rw,Fg=r,Fo=r \
      -e "$SSH_COMMAND" \
      "${PROTECT_FILTERS[@]}" \
      ${SNAPSHOT_ARGS[@]+"${SNAPSHOT_ARGS[@]}"} \
      --filter="merge $IGNORE_FILE" \
      $DEPLOY_PATHS "$REMOTE_SSH:$REMOTE_ROOT_DIR"
  ) 2>&1 | tee "$RSYNC_LOG"

  if [ -n "${COMPOSER_DIR+x}" ]; then
    log "📦 ${GREEN}${BOLD}[ LIVE ]${NORMAL}${NC} Deploying $VENDOR_DIR ..."
    echo >&2
    IFS=$'\n' read -r -d '' -a VENDOR_SNAPSHOT_ARGS < <(snapshotRsyncArgs "${SNAPSHOT_VENDOR_LOG:-}" "$VENDOR_DIR" && printf '\0') || true
    deployVendor ${VENDOR_SNAPSHOT_ARGS[@]+"${VENDOR_SNAPSHOT_ARGS[@]}"} 2>&1 | tee "$VENDOR_RSYNC_LOG"
  fi

  FILES_CHANGED_AT=$(date +%s)
  saveAddedFiles

  logLine
  logSuccess "${GREEN}${BOLD}[ LIVE ]${NORMAL}${NC} Deploy to $PRETTY_REMOTE_ENV completed"
  logLeftovers

  logLine

  TASKS_STATUS=0
  runRemoteTasks deploy || TASKS_STATUS=$?
  logLine
  runSmokeTest "$TASKS_STATUS" || offerRollback
  pruneSnapshots

  logLine
  logSuccess "Done! Be sure to check if everything works as expected on your $PRETTY_REMOTE_ENV site:"
  log "\n${GREEN}$REMOTE_PROTOCOL://$REMOTE_HOST${NC}"
  log ""
  ;;

*)
  logError $USAGE_MESSAGE
  ;;

esac
