# Changelog

## 5.4.0 - 2026-12-22

- Replace `wp-sync-deploy.prepare.php` with a `prepare` callback in the config
- New option `keepSuperseded` keeps superseded build files on the remote for a while

## 5.3.2 - 2026-12-21

- Quiet output for `shell <env> -- <command>`

## 5.3.1 - 2026-12-21

- Fix the abort message of a failing prepare file

## 5.3.0 - 2026-12-21

- New optional `wp-sync-deploy.prepare.php`: run local checks or commands before each deploy or sync

## 5.2.1 - 2026-12-16

- Drop the SessionStart upgrade hint hook, the skill is manual only

## 5.2.0 - 2026-12-14

- Faster deploys: cache the vendor build, parallel smoke test and version check

## 5.1.0 - 2026-12-10

- Add `shell` command: run a command or an interactive shell in the remote root

## 5.0.0 - 2026-12-08

- **Breaking**: Disable the git checks with `git: null` instead of `git: false`
- **Breaking**: Require `production` in the config, `production: null` if there is none
- **Breaking**: Don't deploy `favicon.ico` implicitly
- **Feature**: Show the time in the final deploy message
- **Fix**: deploys exiting silently with disabled git checks

## 4.5.0 - 2026-12-07

- Make the env optional with one remote, add `deploy all`

## 4.4.5 - 2026-12-07

- Provide a which shim for WP-CLI 3 on hosts without which

## 4.4.4 - 2026-11-26

- Don't preserve owner/group on deploy and rollback

## 4.4.3 - 2026-11-19

- Ask about `.minimum-version` after the release notes review
- Remove legacy WP-CLI phars from the web root, whatever their hash
- List every URL of the smoke test with its status

## 4.4.2 - 2026-11-19

- Support jailed remote shells: rely on few remote tools only

## 4.4.1 - 2026-11-19

- Fix exit after confirming the outdated version prompt

## 4.4.0 - 2026-11-18

- Run a smoke test after deploys and rollbacks, roll back on failure
- Don't exit silently if composer's installed.json lacks wp-sync-deploy
- Take a snapshot of files and database before each deploy
- Fix reset_rewrite_rules() on single sites
- add tests via docker + bats
- Reset rewrite rules instead of flushing them in the example tasks file. WP recreates them automatically

## 4.3.8 - 2026-11-17

- Don't lock production tables during database export
- Tasks example: activate_theme() helper, success if the theme is already active

## 4.3.7 - 2026-11-09

- Deploy Composer-built vendor without ignore rules

## 4.3.6 - 2026-11-09

- Deploy `composer.json` needed at runtime

## 4.3.5 - 2026-11-09

- Skill: always deploy the migrations directory
- Suggest php-stubs/wp-cli-stubs for IDE support in the tasks file
- Skill: always deploy Bedrock's public/wp-config.php
- Skill: deploy wp-cli.yml if present, load SSH key only around remote commands

## 4.3.4 - 2026-11-03

- Keep WP-CLI colors on remote servers

## 4.3.3 - 2026-11-03

- Deploy vendor: do not print unchanged directories (via checksum check)
- Sync multisite databases: boot on the imported domain, replace all site domains
- Skill: multisite rewrite flush in the tasks file
- Skill: production: null for remotes that aren't set up yet
- Skill: Bedrock needs additional: ['config']

## 4.3.2 - 2026-10-27

- Skip a missing production remote in config validate, ask for it in config init

## 4.3.1 - 2026-10-27

- Make production optional, require at least one remote

## 4.3.0 - 2026-10-27

- Enable `.git` checks by default, warn about missing `composer:`

## 4.2.1 - 2026-10-27

- Only check the project's own vendor dirs for dev packages

## 4.2.0 - 2026-10-27

- Add `config init`, a setup wizard that detects your local WordPress setup and migrates 3.x setups
(`.env.wp-sync-deploy`, `.deployignore`, tasks file). It only asks for values you didn't set yourself
- Add `config validate` to check your config locally and on all remotes (`--local` skips the remote checks)
- Make the log output more coherent: green `✔` for successes, `⚠️ ` for warnings, `🚨` for errors, also for WP-CLI output
- Clean up the database sync output
- Require typing `push` to confirm `sync staging push`
- Fix `--config` being read as the sync mode in `sync`
- Hide PHP deprecation notices from WP-CLI
- Always deactivate maintenance mode, even if a sync fails or is canceled

## 4.1.0 - 2026-10-27

- Upload the tasks file to ~/.wp-sync-deploy and delete it after each run
- Upload WP-CLI from a local cache to ~/.wp-sync-deploy, share one SSH connection

## 4.0.0 - 2026-10-26

- Run task commands in-process to avoid PHP deprecation notices from WP-CLI child processes
- Add heading for the vendor deploy, indent version check details
- Fix line breaks before rsync output when stdout and stderr are read separately
- Delete locally removed folders despite default ignores, list leftovers, respect `NO_COLOR`, fix missing
line break before rsync output
- Suggest upgrading outdated projects via a `SessionStart` hook, document 2.x upgrade
- Prefer ignore patterns over `export-ignore` for deploy-only rules
- Fix documented `.allow-deployment` location (remote root dir)
- Never prompt on dry runs, summarize what a live deploy will ask instead
- Ask for confirmation when deploying composer dev dependencies
- Replace `.deployignore` with `ignore: new Ignore()`, respect `export-ignore` in `.gitattributes`
- Replace bare domains in multisite network tables on sync
- Also ask for confirmation when deploying unpushed commits to production
- Sync agent skill: generic scripts, `package.json` entry points, Herd PHP note, composer in themes
- Don't deploy the local `vendor` dir through other paths
- Create optional deploy paths on the remote instead of aborting
- Pass `--url` to remote WP-CLI calls
- Ask for confirmation when deploying uncommitted changes to production
- Run version checks before the success message, hide PHP deprecations from remote WP-CLI
- Deploy composer `vendor` dir without dev dependencies
- Use `Hirasso\WPSyncDeploy` namespace, require PHP >= 8.2
- Ship `wp-sync-deploy` agent skill
- Exclude `wp-sync-deploy.config.php` from deploys
- Add upgrade guide for 4.0.0
- Replace `.env.wp-sync-deploy` with typed `wp-sync-deploy.config.php`
- Replace deploy `run` argument with `--dry-run` flag, deploy live by default
