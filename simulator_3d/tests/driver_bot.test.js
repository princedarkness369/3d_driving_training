import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { test } from 'node:test';
import { runScenarios } from './driver_bot.js';

const world = JSON.parse(
  readFileSync(new URL('../public/worlds/aqaba_ayla_world.json', import.meta.url), 'utf8'),
);
// The bot follows the built-in layout, not live OpenStreetMap geometry.
const skip = world.meta.source !== 'built-in-fallback' && 'needs: osm_to_3d_world.py --offline';
const results = skip ? null : runScenarios(world);

test('a compliant run finishes with 100', { skip }, () => {
  assert.deepEqual(results.good.codes, []);
  assert.equal(results.good.score, 100);
  assert.equal(results.good.finished, true);
});

test('an aggressive run logs overspeed and yield violations', { skip }, () => {
  assert.ok(results.fast.codes.includes('OVERSPEED'));
  assert.ok(results.fast.codes.includes('YIELD_SPEED_EXCEEDED'));
  assert.ok(results.fast.score < 80);
});

test('driving against the one-way street is detected', { skip }, () => {
  assert.ok(results.wrongWay.codes.includes('WRONG_WAY'));
});

test('clockwise circulation is detected', { skip }, () => {
  assert.ok(results.clockwise.codes.includes('ROUNDABOUT_DIRECTION'));
});
