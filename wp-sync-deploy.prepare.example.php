<?php

/**
 * Optional checks that run locally before each sync or deploy (also on --dry-run).
 * Copy it to `wp-sync-deploy.prepare.php` next to your config. `\WP_CLI::error()` aborts.
 *
 * @see https://github.com/hirasso/wp-sync-deploy#prepare-each-deploy--sync
 *
 * Debug this file:
 * `wp eval-file wp-sync-deploy.prepare.php deploy production`
 */

namespace WPSyncDeploy\Prepare;

/** Exit if accessed directly */
!defined('ABSPATH') && exit;

/** The current task, either 'sync' or 'deploy' */
$task = $args[0] ?? '';
!in_array($task, ['sync', 'deploy']) && \WP_CLI::error("\$task must either be 'sync' or 'deploy'");

/** The remote environment, either 'production' or 'staging' */
$env = $args[1] ?? '';

/**
 * Example: refuse to deploy a stale frontend build
 */
// if ($task === 'deploy') {
//     $build = get_theme_file_path('build/main.js');
//     $sources = glob(get_theme_file_path('src/*'));
//     $stale = !is_file($build) || max(array_map('filemtime', $sources)) > filemtime($build);
//     $stale && \WP_CLI::error("The build is outdated, run your build first");
// }
