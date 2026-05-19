/**
 * Lightweight build validation for CI.
 * Ensures entry files load without syntax/runtime errors.
 */
const fs = require('fs');
const path = require('path');

const requiredFiles = [
  'src/app.js',
  'src/server.js',
  'src/routes/health.js',
];

requiredFiles.forEach((file) => {
  const fullPath = path.join(process.cwd(), file);
  if (!fs.existsSync(fullPath)) {
    console.error(`Missing required file: ${file}`);
    process.exit(1);
  }
});

require('../src/app');
require('../src/server');

console.log('Build validation passed.');
