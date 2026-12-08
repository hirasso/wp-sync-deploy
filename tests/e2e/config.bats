#!/usr/bin/env bats

load helpers

setup_file() {
	resetSites
}

# Write a variant of the fixture config, edited with sed
configVariant() {
	sed "$1" "$LOCAL/wp-sync-deploy.config.php" >"$LOCAL/wp-sync-deploy.config.variant.php"
}

teardown() {
	rm -f "$LOCAL/wp-sync-deploy.config.variant.php" "$LOCAL/public/favicon.ico"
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
