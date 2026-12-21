#!/usr/bin/env bats

load helpers

@test "shell runs a command in the remote root" {
	run wsd shell staging -- pwd
	[ "$status" -eq 0 ]
	[[ "$output" == *"/srv/staging"* ]]
}

@test "shell prints only the command's output" {
	run wsd shell staging -- pwd
	[ "$status" -eq 0 ]
	[ "$output" = "/srv/staging" ]
}

@test "shell runs pipes from a single argument remotely" {
	run wsd shell staging -- 'echo remote | cat'
	[ "$status" -eq 0 ]
	[[ "$output" == *"remote"* ]]
}

@test "shell passes stdin through" {
	run bash -c "echo 'echo from-\$(pwd)' | (cd '$LOCAL' && packages/wp-sync-deploy/bin/wp-sync-deploy shell production -- sh -s)"
	[ "$status" -eq 0 ]
	[[ "$output" == *"from-/srv/prod"* ]]
}

@test "shell returns the remote exit code" {
	run wsd shell staging -- 'exit 3'
	[ "$status" -eq 3 ]
}

@test "shell refuses a command without --" {
	run wsd shell staging pwd
	[ "$status" -ne 0 ]
	[[ "$output" == *"Usage"* ]]
}
