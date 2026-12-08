<?php

/**
 * Load a wp-sync-deploy.config.php file and print it as shell variables
 * Usage: `php lib/config.php <file>`
 */

require_once dirname(__DIR__) . '/src/Config.php';

/** Upgrade hints for configs written for older versions */
function getUpgradeHint(Throwable $e): string
{
    return match (true) {
        $e instanceof ArgumentCountError && str_contains($e->getMessage(), 'Config::__construct()')
            => 'Since 5.0, production is required: production: new Remote(…), or production: null if there is none',
        $e instanceof TypeError && str_contains($e->getMessage(), '($git)') && str_contains($e->getMessage(), 'false given')
            => 'Since 5.0, git: null disables the git checks',
        default => '',
    };
}

try {
    $config = require $argv[1];
} catch (Throwable $e) {
    $hint = getUpgradeHint($e);
    fwrite(STDERR, $e->getMessage() . PHP_EOL . ($hint ? $hint . PHP_EOL : ''));
    exit(1);
}

if (!$config instanceof Hirasso\WPSyncDeploy\Config) {
    fwrite(STDERR, 'The config file must return an instance of Hirasso\WPSyncDeploy\Config' . PHP_EOL);
    exit(1);
}

echo $config->toShell();
