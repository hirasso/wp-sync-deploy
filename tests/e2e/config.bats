#!/usr/bin/env bats

load helpers

setup_file() {
	resetSites
}

# Write a variant of the fixture config, edited with sed
configVariant() {
	sed "$@" "$LOCAL/wp-sync-deploy.config.php" >"$LOCAL/wp-sync-deploy.config.variant.php"
}

NO_PRODUCTION='/production: new Remote(/,/),/c\
    production: null,'
NO_STAGING='/staging: new Remote(/,/),/d'

teardown() {
	rm -f "$LOCAL/wp-sync-deploy.config.variant.php" "$LOCAL/public/favicon.ico"
	git -C "$LOCAL" checkout -q wp-sync-deploy.config.php
}

@test "init -n writes production: null and lists favicon.ico" {
	echo icon >"$LOCAL/public/favicon.ico"
	rm "$LOCAL/wp-sync-deploy.config.php"

	run wsd config init -n
	[ "$status" -eq 0 ]
	grep -q "production: null," "$LOCAL/wp-sync-deploy.config.php"
	grep -q "'public/favicon.ico'" "$LOCAL/wp-sync-deploy.config.php"

	run wsd config validate --local
	[ "$status" -eq 0 ]
}

@test "validate passes with the fixture config" {
	run wsd config validate --local
	[ "$status" -eq 0 ]
	[[ "$output" == *"The config is valid"* ]]
}

@test "validate warns about an undeployed favicon.ico" {
	echo icon >"$LOCAL/public/favicon.ico"
	run wsd config validate --local
	[ "$status" -eq 0 ]
	[[ "$output" == *"public/favicon.ico isn't deployed"* ]]

	configVariant "s|additional: \['wp-cli.yml'\]|additional: ['wp-cli.yml', 'public/favicon.ico']|"
	run wsd config validate --local --config=wp-sync-deploy.config.variant.php
	[ "$status" -eq 0 ]
	[[ "$output" != *"isn't deployed"* ]]
}

@test "a config without production explains the upgrade" {
	configVariant '/production: new Remote(/,/),/d'
	run wsd config validate --local --config=wp-sync-deploy.config.variant.php
	[ "$status" -ne 0 ]
	[[ "$output" == *"production: null if there is none"* ]]
}

@test "a config without remotes is valid, but can't deploy or sync" {
	configVariant -e "$NO_PRODUCTION" -e "$NO_STAGING"

	run wsd config validate --config=wp-sync-deploy.config.variant.php
	[ "$status" -eq 0 ]
	[[ "$output" == *"No remote configured"* ]]
	[[ "$output" == *"The config is valid"* ]]

	run wsd deploy --dry-run --config=wp-sync-deploy.config.variant.php
	[ "$status" -ne 0 ]
	[[ "$output" == *"No remote configured"* ]]

	run wsd deploy all --dry-run --config=wp-sync-deploy.config.variant.php
	[ "$status" -ne 0 ]
	[[ "$output" == *"No remote configured"* ]]
}

@test "git: null disables the git checks" {
	configVariant 's|^);|    git: null,\n);|'
	run wsd deploy production --dry-run --config=wp-sync-deploy.config.variant.php
	[ "$status" -eq 0 ]
	[[ "$output" == *"Skipping git checks (git: null)"* ]]
	[[ "$output" != *"Your git repo differs"* ]]
}

@test "git: false explains the upgrade" {
	configVariant 's|^);|    git: false,\n);|'
	run wsd config validate --local --config=wp-sync-deploy.config.variant.php
	[ "$status" -ne 0 ]
	[[ "$output" == *"git: null disables the git checks"* ]]
}

@test "commands for a remote set to null fail" {
	configVariant "$NO_PRODUCTION"
	run wsd sync production --config=wp-sync-deploy.config.variant.php
	[ "$status" -ne 0 ]
	[[ "$output" == *"No production remote configured"* ]]
}
