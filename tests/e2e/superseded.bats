#!/usr/bin/env bats

load helpers

BUILD=public/content/themes/e2e/build
STATE=/home/deploy/.wp-sync-deploy/superseded/srv-staging

setup_file() {
	resetSites
	mkdir -p "$LOCAL/$BUILD/chunks"
	echo one >"$LOCAL/$BUILD/main-1.js"
	echo chunk >"$LOCAL/$BUILD/chunks/chunk-1.js"
	sed -i "s|rootDir: '/srv/staging',|rootDir: '/srv/staging', keepSuperseded: [new \\\\Hirasso\\\\WPSyncDeploy\\\\KeepSuperseded('$BUILD')],|" "$LOCAL/wp-sync-deploy.config.php"
	wsd deploy staging --yes
}

latestSnapshot() {
	local dir=/home/deploy/.wp-sync-deploy/snapshots/srv-staging
	echo "$dir/$(sudo ls -1 "$dir" | tail -1)"
}

@test "deploy keeps superseded files" {
	rm "$LOCAL/$BUILD/main-1.js"
	echo two >"$LOCAL/$BUILD/main-2.js"

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" == *"Kept 1 and pruned 0 superseded files"* ]]
	[ -e "/srv/staging/$BUILD/main-1.js" ]
	[ -e "/srv/staging/$BUILD/main-2.js" ]
	sudo grep -qE "^[0-9]+ $BUILD/main-1.js$" "$STATE"
}

@test "dry run lists kept and pruned superseded files" {
	run wsd deploy staging --dry-run
	[ "$status" -eq 0 ]
	[[ "$output" == *"Would keep 1 and prune 0 superseded files"* ]]
}

@test "retention counts from the first deploy without the file" {
	local before=$(sudo cat "$STATE")
	sleep 1

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[ "$(sudo cat "$STATE")" = "$before" ]
}

@test "superseded folders aren't listed as leftovers" {
	rm -r "$LOCAL/$BUILD/chunks"

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" != *"Can't be deleted"* ]]
	[ -e "/srv/staging/$BUILD/chunks/chunk-1.js" ]
}

@test "deploy prunes expired superseded files into the snapshot" {
	echo "1 $BUILD/main-1.js" | asDeploy "cat > $STATE"

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" == *"Kept 1 and pruned 1 superseded files"* ]]
	[ ! -e "/srv/staging/$BUILD/main-1.js" ]
	[ -e "/srv/staging/$BUILD/chunks/chunk-1.js" ]
	sudo test -e "$(latestSnapshot)/files/$BUILD/main-1.js"
	! sudo grep -q main-1.js "$STATE" || false
}

@test "rollback restores pruned superseded files" {
	run wsd rollback staging --yes
	[ "$status" -eq 0 ]
	[ -e "/srv/staging/$BUILD/main-1.js" ]
}

@test "files that reappear locally aren't superseded anymore" {
	echo one >"$LOCAL/$BUILD/main-1.js"

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	! sudo grep -q main-1.js "$STATE" || false
	sudo grep -q chunk-1.js "$STATE"
}

@test "a missing keepSuperseded folder stops the deploy" {
	mv "$LOCAL/$BUILD" "$LOCAL/build.bak"

	run wsd deploy staging --yes
	mv "$LOCAL/build.bak" "$LOCAL/$BUILD"
	[ "$status" -ne 0 ]
	[[ "$output" == *"doesn't exist locally"* ]]
	[ -e "/srv/staging/$BUILD/main-2.js" ]
}

@test "a keepSuperseded folder outside the deploy paths is invalid" {
	sed -i "s|KeepSuperseded('$BUILD')|KeepSuperseded('public/elsewhere')|" "$LOCAL/wp-sync-deploy.config.php"

	run wsd config validate --local
	[ "$status" -ne 0 ]
	[[ "$output" == *"must be inside the deploy paths"* ]]
}
