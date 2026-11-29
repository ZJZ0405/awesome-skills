#!/usr/bin/env node
// Offline build: importing a GitHub pull request over the network is disabled.
console.error('archify code-analysis import-review: disabled in the offline build (GitHub access removed).');
process.exit(2);
