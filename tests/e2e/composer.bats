#!/usr/bin/env bats

load helpers

LIB=/srv/e2e-lib
VENDOR=/srv/staging/vendor/e2e/lib

# Release a version of the local package and update the project's vendor dir
releaseLib() {
	printf '{"name": "e2e/lib", "version": "%s"}\n' "$1" >"$LIB/composer.json"
	echo "$1" >"$LIB/version.txt"
	composer update --working-dir="$LOCAL" --quiet --no-interaction
}

# Release a version of the local package as a zip in an artifact repository, which allows caching
releaseArtifact() {
	local artifacts="$BATS_FILE_TMPDIR/artifacts"
	printf '{"name": "e2e/lib", "version": "%s"}\n' "$1" >"$LIB/composer.json"
	echo "$1" >"$LIB/version.txt"
	rm -rf "$artifacts" && mkdir -p "$artifacts"
	composer archive --working-dir="$LIB" --format=zip --dir="$artifacts" --quiet
	cat >"$LOCAL/composer.json" <<EOF
{
    "repositories": [{"type": "artifact", "url": "$artifacts"}, {"packagist.org": false}],
    "require": {"e2e/lib": "*"}
}
EOF
	composer update --working-dir="$LOCAL" --quiet --no-interaction
}

setup_file() {
	resetSites
	rm -rf ~/.cache/wp-sync-deploy/vendor
	sudo rm -rf "$LIB" && sudo install -d -o dev -g dev "$LIB"
	cat >"$LOCAL/composer.json" <<EOF
{
    "repositories": [{"type": "path", "url": "$LIB", "options": {"symlink": false}}, {"packagist.org": false}],
    "require": {"e2e/lib": "*"}
}
EOF
	sed -i 's|^);|    composer: new \\Hirasso\\WPSyncDeploy\\Composer(),\n);|' "$LOCAL/wp-sync-deploy.config.php"
	releaseLib 1.0.0
}

@test "deploy creates the vendor dir" {
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[ "$(cat "$VENDOR/version.txt")" = 1.0.0 ]
}

@test "rollback restores the vendor dir" {
	echo new >"$LIB/new.txt"
	releaseLib 1.1.0
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[ "$(cat "$VENDOR/version.txt")" = 1.1.0 ]
	[ -e "$VENDOR/new.txt" ]

	run wsd rollback staging --yes
	[ "$status" -eq 0 ]
	[ "$(cat "$VENDOR/version.txt")" = 1.0.0 ]
	[ ! -e "$VENDOR/new.txt" ]
}

@test "rollback removes a vendor dir the deploy created" {
	run wsd rollback staging --yes
	[ "$status" -eq 0 ]
	[ ! -e "$VENDOR" ]
}

@test "path repositories disable the vendor cache" {
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" == *"without dev dependencies"* ]]
	[[ "$output" != *"using the cached build"* ]]
}

@test "deploy reuses the cached vendor build" {
	releaseArtifact 2.0.0
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" == *"without dev dependencies"* ]]

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" == *"using the cached build"* ]]
	[[ "$output" != *"without dev dependencies"* ]]
	[ "$(cat "$VENDOR/version.txt")" = 2.0.0 ]
}

@test "deploy rebuilds the vendor dir after composer.lock changed" {
	releaseArtifact 2.1.0
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" == *"without dev dependencies"* ]]
	[ "$(cat "$VENDOR/version.txt")" = 2.1.0 ]
	[ "$(ls ~/.cache/wp-sync-deploy/vendor/*/ | wc -l)" -eq 1 ]
}
