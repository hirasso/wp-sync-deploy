# WordPress Sync & Deploy

Sync and deploy your WordPress website between environments 🔀

- sync your WordPress database from production or staging to your local dev environment
- deploy your local core, plugins, mu-plugins and theme to production or staging
- run common tasks through wp-cli on the remote server to ensure your deploy works as expected
- tested on OSX and Linux systems

> [!NOTE]
>  For less technical users I recommend to use a plugin instead. For database migrations, I'd recommend [WP Migrate](https://deliciousbrains.com/wp-migrate-db-pro/). For deployment, I'd recommend good old (S)FTP.

## Prerequisites

- A writable SSH home directory on the **remote server**. wp-sync-deploy brings its own [WP-CLI](https://wp-cli.org/) and uploads it to `~/.wp-sync-deploy/`, outside of the web root
- Little else on the **remote server**: a POSIX shell with `cat`, `ls`, `mkdir`, `rm` and `rmdir`, plus `rsync`, PHP and the MySQL client tools WP-CLI uses. Restricted (jailed) SSH shells of shared hosters are fine
- PHP >= 8.2 on your **local machine**
- A WordPress directory structure similar to this (adjustable through a [`wp-sync-deploy.config.php`](#configuration) file):

```shell
.
├── content # your WordPress content folder (equivalent to the standard wp-content)
│  ├── plugins
│  ├── themes
│  ├── ...
├── core # your WordPress core folder (wp-admin, wp-includes, ...)
├── index.php # main WordPress entry file
└── wp-config.php # your wp-config file
```

> [!TIP]
> While it's easy to setup the custom directory structure yourself, I'd recommend to use a framework
> like [Bedrock](https://roots.io/bedrock/), [WPStarter](https://github.com/wecodemore/wpstarter) or
> [wordplate](https://github.com/vinkla/wordplate). All of these provide amazing convenience features for
> modern WordPress development.

## Installation

```shell
composer require --dev hirasso/wp-sync-deploy
```

All commands are then available through a single binary:

```shell
vendor/bin/wp-sync-deploy <config|sync|deploy|upload> [args]
```

Optionally, add script aliases to your project's `composer.json`:

```json
"scripts": {
  "sync": "wp-sync-deploy sync",
  "deploy": "wp-sync-deploy deploy",
  "upload": "wp-sync-deploy upload"
},
"config": {
  "process-timeout": 0
}
```

…so that you can run `composer deploy production`. The `process-timeout` prevents composer from aborting long-running syncs and deploys.

> [!WARNING]
> Composer silently drops options like `--config` or `--paths` that are passed to script aliases. Separate them with `--`:
>
> ```shell
> composer deploy -- production --config=my-custom.config.php
> ```

### Setup

Run this command:

```shell
vendor/bin/wp-sync-deploy config init
```

(`vendor/bin/wp-sync-deploy setup` still works as an alias.) It detects your local WordPress setup (URL, root, core, content and public dirs, git repo, composer) through WP-CLI, asks for your remote servers with the detected values as defaults, writes the config and validates it.

With `-n` (`--no-interaction`, also used automatically without a terminal), it writes the detected local values and `production: null` without asking.

You should now have these two files in your working directory:

### `wp-sync-deploy.config.php`

This file holds all information about your environments (local, staging, production). See [Configuration](#configuration).

### `wp-sync-deploy.tasks.php`

This file is used to run [automated tasks](#run-automated-tasks-after-each-deploy--sync-) after each deploy or sync. You can adjust this file as you wish or delete it if you don't want it to be executed.

For IDE support in this file, install the WP-CLI stubs: `composer require --dev php-stubs/wp-cli-stubs`

### Validate

After adjusting your config, check it:

```shell
vendor/bin/wp-sync-deploy config validate           # all environments
vendor/bin/wp-sync-deploy config validate --local   # skip the remote checks
```

This prints the resolved config and checks your local paths, git repo and rsync. For each remote, it checks the SSH connection, the remote root, `.allow-deployment` (deploy strategy `conservative`) and the command line PHP version, and uploads WP-CLI. It also compares each configured URL with the home URL in WordPress.

## Remote server preparation

wp-sync-deploy performs a few security checks before proceeding with a deploy:

- [x] Do all directories marked for deployment exist locally? Do the WordPress core, plugins and themes directories exist remotely? (other directories like `mu-plugins` are created if missing)
- [x] Does a hidden file `.allow-deployment` exist in the remote environment's root dir (`rootDir`)?
- [x] Does the local _command-line_ PHP version match the one on the remote environment?
- [x] Does the local _web-facing_ PHP version match the one on the remote environment?

So when you are starting, you will need to

- Perform the first deployment manually (or via the [upload](#simple-upload) command)
- Add an empty file `.allow-deployment` to your remote root dir (`rootDir`)
- Make sure that your local and remote server are set to use the same PHP version

## Usage

### Synchronise the database between environments

```shell
# sync the database from your production server
vendor/bin/wp-sync-deploy sync production

# sync the database from your staging server
vendor/bin/wp-sync-deploy sync staging

# push your local database to your staging server (asks you to type `push` to confirm)
vendor/bin/wp-sync-deploy sync staging push

# Backup the remote database and store it locally
vendor/bin/wp-sync-deploy sync <production|staging> backup
```

> [!TIP]
> With only one remote configured, the environment is optional for every command, e.g. `vendor/bin/wp-sync-deploy sync backup` or `vendor/bin/wp-sync-deploy deploy --dry-run`.

> [!NOTE]
> Pushing your local database is only possible to the staging server.

**Multisite:** the other site domains (e.g. mapped domains) are replaced too. Their local domain is the remote domain plus the suffix of your local host: with `example.com` → `example.com.ddev.site:8443`, `example.org` becomes `example.org.ddev.site:8443`. Domains that don't follow this scheme are skipped with a warning.

### Deploy your local files to remote environments

```shell
# preview the deploy to your production server (dry run)
vendor/bin/wp-sync-deploy deploy production --dry-run

# deploy your files to your production server
vendor/bin/wp-sync-deploy deploy production

# deploy your files to your staging server
vendor/bin/wp-sync-deploy deploy staging

# deploy without the confirmation prompt
vendor/bin/wp-sync-deploy deploy production --yes

# deploy to staging, then production (stops at the first failure)
vendor/bin/wp-sync-deploy deploy all
```

> [!WARNING]
> Since 4.0.0, deploys are live by default. Use `--dry-run` for a preview.

Before deploying, wp-sync-deploy asks for confirmation if the remote WordPress version is newer than the local one (e.g. after a security update applied on the server). The same goes for plugins and themes that are newer at the remote or missing locally (e.g. after an update or install via wp-admin), as the deploy would downgrade or remove them.

If your root dir is in a git repo, deploys to production also ask for confirmation on a branch other than `master` or `main` and on uncommitted or unpushed changes. Configure this with `git: new Git(dir: …, productionBranch: …)` (e.g. if your repo is your theme), or disable it with `git: null`.

A `--dry-run` never asks for confirmation. Instead, it lists everything a live deploy will ask about at the end.

### Snapshots

Before each deploy, wp-sync-deploy takes a snapshot on the remote server: the database, the files the deploy overwrites or deletes, and a list of the files it adds. Only changed files are stored, so a snapshot is mostly the size of the database dump. The site stays online while the snapshot is taken.

Snapshots are stored in `~/.wp-sync-deploy/snapshots/` in the SSH user's home, outside the web root (the deploy refuses to store them inside the web root). The two newest are kept per remote. Change this with `keepSnapshots` per remote, `0` disables them:

```php
staging: new Remote(
    // ...
    keepSnapshots: 0,
),
```

### Keep superseded build files

A deploy deletes remote files that don't exist locally anymore, e.g. hashed build files like `main-<hash>.js` and their chunks. Pages that are still cached (a page cache like WP Super Cache, the browser's back/forward cache, a tab opened before the deploy) then request files that are gone and break.

To prevent that, keep superseded files in a folder on the remote for a while:

```php
use Hirasso\WPSyncDeploy\KeepSuperseded;

production: new Remote(
    // ...
    keepSuperseded: [
        new KeepSuperseded(path: 'web/app/themes/my-theme/build', days: 7),
    ],
),
```

- `path` is relative to the root dir and must be inside the deployed paths. It must exist locally, so the deploy stops if you forgot to build
- `days` (default `7`) count from the first deploy without the file, not from its modification time. A file that reappears locally is current again
- Expired files are pruned by the next deploy. With [snapshots](#snapshots), they go into the snapshot, so a rollback restores them
- The state is stored in `~/.wp-sync-deploy/superseded/` in the SSH user's home

### Roll back a deploy

```shell
# restore files and database from before the latest deploy
vendor/bin/wp-sync-deploy rollback production

# without the confirmation prompt
vendor/bin/wp-sync-deploy rollback production --yes
```

A rollback restores the latest [snapshot](#snapshots): it removes the files the deploy added, restores the ones it overwrote or deleted and imports the database. Files and database are always restored together, as old code on a new database (or the other way around) is broken by definition. The site is in maintenance mode meanwhile.

> [!WARNING]
> Database changes since the deploy (new posts, comments, orders, ...) are lost. The prompt shows how old the snapshot is.

- Run it again to go back one more deploy, as long as there are snapshots
- A rollback can't be undone. Fix a bad rollback by deploying again
- Your tasks file doesn't run, as it could run migrations again. Transients, the object cache and the rewrite rules are reset instead
- Tables created after the snapshot (e.g. by a plugin update) are dropped. Only tables with your WordPress table prefix are touched
- A bug noticed days later is better fixed by deploying a fix: a rollback would also lose all content since

### Smoke test

After each deploy and rollback, wp-sync-deploy requests the home URL of every site and the latest post of each public post type (e.g. a post, a page, a product). Each must return a 2xx status without a PHP error. The URLs are requested in parallel, up to 8 at a time. Every URL is listed with its status and ✔ or ✘. Single posts matter: broken rewrite rules can leave the home page working while every post returns 404. Failed tasks count as a failed smoke test too.

If the smoke test fails after a deploy, wp-sync-deploy asks whether to roll back. With `--yes`, it rolls back automatically, as nobody is there to answer. Either way, the deploy exits with an error.

### Composer dependencies

With `composer: new Composer()` in your config, wp-sync-deploy deploys your `vendor` directory **without dev dependencies**. Your local `vendor` directory stays untouched. The build is cached in `~/.cache/wp-sync-deploy/vendor` and reused until `composer.json`, `composer.lock` or your composer version change. `path` repositories disable the cache, as their contents can change without changing `composer.lock`. The built vendor directory is deployed in full, without applying any ignore rules. Don't add `vendor` to `additional` in this case.

If your `composer.json` is not in the root dir (e.g. inside your theme), pass its location: `new Composer(dir: 'content/themes/my-theme')`.

wp-sync-deploy asks for confirmation if the `vendor` directory in your root dir or git repo contains dev dependencies, and suggests the matching `new Composer()` config. The `vendor` directories that third-party plugins ship are not checked.

`config validate` warns if your `composer.lock` contains runtime libraries but your config has no `composer:`. Projects that only use composer for dev tools or for installing plugins and themes don't need it.

### Simple Upload

To make sure you are uploading to the correct directory, the remote directory needs to
contain a file `.allow-deployment`

```shell
# Upload files to the remote root
vendor/bin/wp-sync-deploy upload <environment> --paths

# For example:
vendor/bin/wp-sync-deploy upload staging --paths=".env wp-cli.yml config public vendor"
```

### Run commands on a remote

Runs in the remote root dir, over the same SSH connection settings as everything else:

```shell
# open an interactive shell
vendor/bin/wp-sync-deploy shell production

# run a command
vendor/bin/wp-sync-deploy shell production -- wp option get home

# pipes and redirects run remotely when quoted
vendor/bin/wp-sync-deploy shell production -- 'du -sh public/* | sort -h'

# stdin is passed through, e.g. to run a local script remotely
vendor/bin/wp-sync-deploy shell production -- bash -s < script.sh
```

The arguments after `--` are joined with spaces, like `ssh` does. The exit code is the remote command's. Only the command's output is printed, so you can pipe or capture it; errors still go to stderr.

## Run automated tasks after each deploy / sync ✨

wp-sync-deploy will **automatically run tasks on the target server** when you sync or deploy. Modify the `wp-sync-deploy.tasks.php` file created by the [setup command](#setup), to customize which tasks should be executed.

Default tasks defined in the file are:

- Optionally delete all transients
- Optionally delete your static cache
- When deploying: Optionally update the database (`wp core update-db`)
- When deploying: Optionally reset the rewrite rules of every site (`reset_rewrite_rules()`, rebuilt by WordPress on the next request)
- When deploying: Optionally activate your theme (`activate_theme()`, unlike `wp theme activate` reports an already active theme as success)

WordPress sites stay online during a deploy. If a migration in your tasks breaks the code that is still live, wrap it in `maintenance-mode activate` / `deactivate` (commented out in the example file).

> [!IMPORTANT]
> If your tasks run project migrations (e.g. from `database/migrations`), add their folder to `paths: new Paths(additional: […])`. Otherwise, the migrations aren't deployed and the runner on the server finds nothing to do and reports success.

## Prepare each deploy / sync

The optional `prepare` callback in your config **runs locally before** each deploy (also `--dry-run`) and each sync (`pull`/`push`), before anything touches the remote. Use it for checks like a stale build. It runs with plain PHP (without WordPress) in your local root dir. Throwing an exception aborts the command:

```php
return new Config(
    // ...
    prepare: function (string $task, string $env) { // 'deploy' or 'sync', 'production' or 'staging'
        $build = 'web/app/themes/my-theme/build/main.js';
        $sources = glob('web/app/themes/my-theme/src/*');
        if ($task === 'deploy' && (!is_file($build) || max(array_map('filemtime', $sources)) > filemtime($build))) {
            throw new RuntimeException('The build is outdated, run your build first');
        }
    },
);
```

## Configuration

wp-sync-deploy is configured through a `wp-sync-deploy.config.php` file returning a typed `Hirasso\WPSyncDeploy\Config` object. Your IDE will autocomplete and document all options. Have a look at the [example file](wp-sync-deploy.config.example.php).

`production` is required: `production: new Remote(…)`, or `production: null` if there is none (yet). `staging` is optional. Without any remote, `config validate` checks your local setup, and `sync` and `deploy` stop with an error.

The file is meant to be **committed**. For secrets like HTTP auth credentials, use environment variables exported in your shell:

```php
httpAuth: getenv('STAGING_HTTP_AUTH') ?: null,
```

> [!IMPORTANT]
> Since 4.0.0, `.env.wp-sync-deploy` is not supported anymore. See [Upgrading from 3.x](#upgrading-from-3x).

### Custom config file

By default, wp-sync-deploy looks for the closest `wp-sync-deploy.config.php` file. You can override this with the `--config` option:

```shell
vendor/bin/wp-sync-deploy sync production --config=my-custom.config.php
vendor/bin/wp-sync-deploy deploy production --config=my-custom.config.php
vendor/bin/wp-sync-deploy upload staging --paths="..." --config=my-custom.config.php
```

> [!NOTE]
> `--config` must come after the required positional arguments.

## Ignored files

wp-sync-deploy ignores common dev files during a deploy (`node_modules`, dotfiles, `package.json`, `*.sql`, ...). See `Ignore::DEFAULTS` in [src/Config.php](src/Config.php) for the full list.

`composer.json` is deployed because plugins and themes may read it at runtime.

The vendor directory built with `composer: new Composer()` is exempt from all ignore rules (defaults, custom patterns and `export-ignore`). Vendor directories deployed through regular paths still follow the rules below.

Add your own rules in your config:

```php
$theme = 'content/themes/my-theme';

return new Config(
    // ...
    ignore: new Ignore(
        patterns: ["$theme/assets-src", "$theme/build.mjs", "$theme/*.md"], // added to the defaults
        gitattributes: true, // respect export-ignore (default)
        defaults: true,      // use the built-in list (default)
    ),
);
```

Patterns are relative to your root dir and unanchored. `*` doesn't cross `/`, so `$theme/*.md` only matches Markdown files in the theme root.

Files marked as `export-ignore` in `.gitattributes` files inside your themes and plugins are not deployed either. That's handy for themes and plugins you also distribute as an archive (zip, `git archive`, wp.org), where "not in the zip" and "not deployed" mean the same. Otherwise, prefer `patterns`, so all deploy rules live in one place.

```gitattributes
/tests export-ignore
*.md export-ignore
```

Ignored files are never deleted on the remote, with one exception: when you remove a folder locally, its remote copy is deleted together with any files matched by the defaults or `export-ignore` (e.g. a leftover `.htaccess` or `node_modules`). Files matched by your own `patterns` are never touched, so they keep such a folder alive. Don't add catch-alls like `.*` there. Folders that can't be deleted are listed at the end of each deploy.

## Upgrading from 4.x

5.0.0 contains breaking changes. `config validate` points you to each of them:

- **`production` is required.** Add `production: null` if your project has no production server (yet)
- **`git: null` disables the git checks**, replacing `git: false`
- **`favicon.ico` isn't deployed implicitly anymore.** Add it to `paths: new Paths(additional: ['public/favicon.ico'])` (relative to your root dir). `additional` accepts files and directories

## Upgrading from 3.x

4.0.0 contains breaking changes. Most of them are migrated automatically:

```shell
vendor/bin/wp-sync-deploy config init
```

It finds your `.env.wp-sync-deploy`, takes over the values you set yourself (the local URL comes from WordPress) and only asks for the rest: values still as in the old example file and new options like `composer: new Composer()`. With `-n`, it doesn't ask at all. It writes `wp-sync-deploy.config.php` next to the old file (including custom `.deployignore` rules), removes the old files (`git rm` if tracked, otherwise renamed to `.bak`), uses the `run()` helper in your tasks file, lists what's left to do and runs [`config validate`](#validate).

- **Deploys are live by default.** The `run` argument has been removed. Use `--dry-run` for a preview
- **`.env.wp-sync-deploy` has been replaced by `wp-sync-deploy.config.php`.** `config init` converts it, see the table below for the mapping
- **PHP >= 8.2** is required on your local machine
- **`vendor` is deployed without dev dependencies** if you add `composer: new Composer()` and remove `vendor` from `additional`
- **`.deployignore` has been replaced** by [`ignore: new Ignore()`](#ignored-files). Its `-p` rules (e.g. `package.json`, `*.config.js`, `README.md`) never worked before and are now applied

| `.env.wp-sync-deploy`                           | `wp-sync-deploy.config.php`         |
| ----------------------------------------------- | ----------------------------------- |
| `LOCAL_PROTOCOL` + `LOCAL_HOST`                 | `local: new Local(url: …)`          |
| `LOCAL_HTTP_AUTH`                               | `local: new Local(httpAuth: …)`     |
| `LOCAL_ROOT_DIR`                                | `local: new Local(rootDir: …)`      |
| `PUBLIC_DIR`                                    | `paths: new Paths(public: …)`       |
| `WP_CONTENT_DIR`                                | `paths: new Paths(wpContent: …)`    |
| `WP_CORE_DIR`                                   | `paths: new Paths(wpCore: …)`       |
| `ADDITIONAL_DIRS`                               | `paths: new Paths(additional: […])` |
| `vendor` in `ADDITIONAL_DIRS`                  | `composer: new Composer()`          |
| `GIT_DIR`                                       | `git: new Git(dir: …)`              |
| `PRODUCTION_BRANCH`                             | `git: new Git(productionBranch: …)` |
| `PROD_PROTOCOL` + `PROD_HOST`                   | `production: new Remote(url: …)`    |
| `PROD_SSH`, `PROD_SSH_PORT`                     | `ssh: …`, `sshPort: …`              |
| `PROD_ROOT_DIR`                                 | `rootDir: …`                        |
| `PROD_PHP_BINARY`                               | `phpBinary: …`                      |
| `PROD_HTTP_AUTH`                                | `httpAuth: …`                       |
| `PROD_DEPLOY_STRATEGY`                          | `deployStrategy: DeployStrategy::…` |
| `STAG_*`                                        | `staging: new Remote(…)`            |

In your `wp-sync-deploy.tasks.php`, run commands with `\WP_CLI::runcommand('…', ['launch' => false])` (see the `run()` helper in the [example file](wp-sync-deploy.tasks.example.php)). Otherwise, PHP 8.5 deprecation notices from WP-CLI show up for each command.

If you have a custom `.deployignore`, move your rules to `ignore: new Ignore(patterns: [...])` (see [Ignored files](#ignored-files)) and delete the file.

## AI agents

This repo ships an [agent skill](skills/wp-sync-deploy/SKILL.md) that sets up or upgrades wp-sync-deploy in your project:

```shell
npx skills add hirasso/wp-sync-deploy
```

## Other notes

Set `NO_COLOR=1` to disable colored output. Colors are also off when the output isn't a terminal.

Before each run, wp-sync-deploy checks if an important update is available and asks for confirmation before proceeding with an outdated version.
