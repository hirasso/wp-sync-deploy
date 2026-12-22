#!/usr/bin/env bats

load helpers

setup_file() {
	resetSites
}

THEME=public/content/themes/e2e

@test "dry run changes nothing" {
	echo new >"$LOCAL/$THEME/new.php"

	run wsd deploy staging --dry-run
	[ "$status" -eq 0 ]
	[ ! -e "/srv/staging/$THEME/new.php" ]
}

@test "deploy transfers new, changed and deleted files" {
	echo new >"$LOCAL/$THEME/new.php"
	echo '/* changed */' >>"$LOCAL/$THEME/style.css"
	rm "$LOCAL/public/content/plugins/e2e/obsolete.php"
	asDeploy "mkdir -p /srv/staging/public/content/uploads && touch /srv/staging/public/content/uploads/keep.jpg"

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[ -e "/srv/staging/$THEME/new.php" ]
	[[ "$output" =~ "Deployed to staging at "[0-9]{2}:[0-9]{2}:[0-9]{2} ]]
	grep -q changed "/srv/staging/$THEME/style.css"
	[ ! -e /srv/staging/public/content/plugins/e2e/obsolete.php ]
	[ -e /srv/staging/public/content/uploads/keep.jpg ]
	grep -q "'staging'" /srv/staging/public/wp-config.php
}

@test "deploy runs the tasks" {
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[[ "$output" == *"Reset the rewrite rules"* ]]
	[ "$(httpStatus http://staging.test/post-on-staging/)" = 200 ]
}

@test "deploy includes favicon.ico only if listed in additional" {
	echo icon >"$LOCAL/public/favicon.ico"
	sed "s|additional: \['wp-cli.yml'\]|additional: ['wp-cli.yml', 'public/favicon.ico']|" "$LOCAL/wp-sync-deploy.config.php" >"$LOCAL/wp-sync-deploy.config.favicon.php"

	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	[ ! -e /srv/staging/public/favicon.ico ]

	run wsd deploy staging --yes --config=wp-sync-deploy.config.favicon.php
	rm "$LOCAL/public/favicon.ico" "$LOCAL/wp-sync-deploy.config.favicon.php"
	[ "$status" -eq 0 ]
	[ -e /srv/staging/public/favicon.ico ]
}

@test "deploy removes legacy WP-CLI phars from the web root" {
	asDeploy "touch /srv/staging/public/wp-cli-0123456789.phar /srv/staging/public/wp-cli-abcdef0123.phar"
	run wsd deploy staging --yes
	[ "$status" -eq 0 ]
	! ls /srv/staging/public/wp-cli-*.phar 2>/dev/null || false
}

@test "deploy to production requires .allow-deployment" {
	commitLocal
	asDeploy "rm /srv/prod/.allow-deployment"

	run wsd deploy production --yes
	asDeploy "touch /srv/prod/.allow-deployment"
	[ "$status" -ne 0 ]
	[[ "$output" == *".allow-deployment"* ]]
}

@test "deploy to production" {
	run wsd deploy production --yes
	[ "$status" -eq 0 ]
	[ -e "/srv/prod/$THEME/new.php" ]
	[ "$(httpStatus http://prod.test/post-on-prod/)" = 200 ]
}

@test "deploy works if composer's installed.json lacks the package" {
	# The package is in packages/wp-sync-deploy, see installPackage
	mkdir -p "$LOCAL/composer"
	echo '{"packages": []}' >"$LOCAL/composer/installed.json"

	run wsd deploy staging --dry-run
	rm -r "$LOCAL/composer"
	[ "$status" -eq 0 ]
}

@test "deploy defaults to the only configured remote" {
	sed '/production: new Remote(/,/),/c\
    production: null,' "$LOCAL/wp-sync-deploy.config.php" >"$LOCAL/wp-sync-deploy.config.staging.php"

	run wsd deploy --dry-run --config=wp-sync-deploy.config.staging.php
	rm "$LOCAL/wp-sync-deploy.config.staging.php"
	[ "$status" -eq 0 ]
	[[ "$output" == *"Remote: staging (the only one configured)"* ]]
	[[ "$output" == *"Deploy preview to staging completed"* ]]
}

@test "deploy without env requires it if several remotes are configured" {
	run wsd deploy --dry-run
	[ "$status" -ne 0 ]
	[[ "$output" == *"Please provide the remote environment: staging or production"* ]]
}

@test "deploy all stops at the first failure" {
	echo all >"$LOCAL/$THEME/all.php"
	commitLocal
	asDeploy "rm /srv/staging/.allow-deployment"

	run wsd deploy all --yes
	asDeploy "touch /srv/staging/.allow-deployment"
	[ "$status" -ne 0 ]
	[ ! -e "/srv/prod/$THEME/all.php" ]
}

@test "deploy all deploys to staging, then production" {
	run wsd deploy all --yes
	[ "$status" -eq 0 ]
	[ -e "/srv/staging/$THEME/all.php" ]
	[ -e "/srv/prod/$THEME/all.php" ]
	[[ "$output" == *"Deploy to staging completed"*"Deploy to production completed"* ]]
}

@test "deploy runs the prepare callback in the local root dir without WordPress, also on dry runs" {
	writePrepareConfig <<'PHP'
function (string $task, string $env) {
        echo "prepare: $task $env " . getcwd() . ' ' . (defined('ABSPATH') ? 'wp' : 'no-wp');
    }
PHP
	run bash -c "cd '$LOCAL/public' && ../packages/wp-sync-deploy/bin/wp-sync-deploy deploy staging --dry-run --config=../wp-sync-deploy.config.prepare.php"
	rm "$LOCAL/wp-sync-deploy.config.prepare.php"
	[ "$status" -eq 0 ]
	[[ "$output" == *"prepare: deploy staging $LOCAL no-wp"* ]]
}

@test "a failing prepare callback aborts the deploy" {
	echo new >"$LOCAL/$THEME/prepared.php"
	echo 'function () { throw new RuntimeException("stale build"); }' | writePrepareConfig
	run wsd deploy staging --yes --config=wp-sync-deploy.config.prepare.php
	rm "$LOCAL/wp-sync-deploy.config.prepare.php" "$LOCAL/$THEME/prepared.php"
	[ "$status" -ne 0 ]
	[[ "$output" == *"stale build"* ]]
	[[ "$output" == *"Aborted by the prepare callback"* ]]
	[ ! -e "/srv/staging/$THEME/prepared.php" ]
}