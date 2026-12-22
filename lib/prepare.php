<?php

/**
 * Run the `prepare` callback of a wp-sync-deploy.config.php file in the local root dir
 * Usage: `php lib/prepare.php <file> <task> <env>`
 */

require_once dirname(__DIR__) . '/src/Config.php';

[, $file, $task, $env] = $argv;

try {
    $config = require $file;
    chdir($config->local->rootDir);
    $config->prepare?->__invoke($task, $env);
} catch (Throwable $e) {
    fwrite(STDERR, $e->getMessage() . PHP_EOL);
    exit(1);
}
