// Copy the built bundle into the Flutter assets folder.
import { cpSync, mkdirSync, readdirSync, rmSync } from 'node:fs';
import { fileURLToPath } from 'node:url';

const dist = fileURLToPath(new URL('../dist/', import.meta.url));
const target = fileURLToPath(new URL('../../frontend_flutter/assets/simulator_3d/', import.meta.url));

mkdirSync(target, { recursive: true });
for (const name of readdirSync(target)) {
  if (name.endsWith('.js') || name.endsWith('.css') || name === 'index.html') {
    rmSync(`${target}${name}`);
  }
}
cpSync(dist, target, { recursive: true });
console.log(`Copied simulator bundle to ${target}`);
