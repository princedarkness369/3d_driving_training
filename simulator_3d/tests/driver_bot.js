// Headless waypoint-following driver (specification 11.2).
import { SCENARIOS } from '../src/config.js';
import { VehiclePhysics3D } from '../src/physics/vehicle_physics_3d.js';
import { JordanTrafficRules } from '../src/rules/jordan_traffic_rules.js';
import { prepareScenario } from '../src/rules/scenario.js';

const ringPoint = (degrees) => [
  15 * Math.cos((degrees * Math.PI) / 180),
  -15 * Math.sin((degrees * Math.PI) / 180),
];

export const HAMMAMAT_PATH = [
  [150, -12.9], [110, -12.9], [60, -12.9], [30, -12.7], [18, -11.5],
  ...[48, 70, 90, 115, 140, 160, 180, 200, 225, 250, 270, 290, 312].map(ringPoint),
  [18, 11.5], [30, 12.7], [40, 12.9], [90, 12.9], [155, 12.9],
];

export function drive(world, path, { targetKmh, useIndicators, start }) {
  const scenario = prepareScenario(world, SCENARIOS.aqaba_hammamat_ayla);
  const rules = new JordanTrafficRules(world, 'aqaba_hammamat_ayla', scenario);
  const car = new VehiclePhysics3D();
  const [x, z, heading] = start ?? [...scenario.spawn, scenario.heading];
  car.reset(x, z, heading);
  const dt = 1 / 60;
  let next = 0;
  for (let i = 0; i < 60 * 240 && next < path.length && !rules.finished; i += 1) {
    const [tx, tz] = path[next];
    if (Math.hypot(tx - car.pos.x, tz - car.pos.z) < 3.5) {
      next += 1;
      continue;
    }
    const wanted = Math.atan2(-(tz - car.pos.z), tx - car.pos.x);
    const error = Math.atan2(Math.sin(wanted - car.heading), Math.cos(wanted - car.heading));
    const radius = Math.hypot(car.pos.x, car.pos.z);
    const limit = Math.min(targetKmh(radius), 100) / 3.6;
    const throttle = Math.max(-1, Math.min(1, (limit - car.speed) * 0.8 + limit * 0.045));
    const steer = Math.max(-1, Math.min(1, -error * 2.5));
    let indicator = 'NONE';
    // Signal on approach, then again before leaving on the south-east side.
    if (useIndicators && radius < 40) indicator = car.pos.z > 0 ? 'RIGHT' : 'LEFT';
    car.update(dt, { throttle, steer }, rules.isOffRoad(car.pos.x, car.pos.z));
    rules.update(car, indicator, dt);
  }
  return rules;
}

export const compliant = {
  targetKmh: (radius) => (radius < 45 ? 16 : 34),
  useIndicators: true,
};
export const aggressive = { targetKmh: () => 62, useIndicators: false };

export function runScenarios(world) {
  const codes = (rules) => rules.violations.map((v) => v.code);
  const good = drive(world, HAMMAMAT_PATH, compliant);
  const fast = drive(world, HAMMAMAT_PATH, aggressive);
  const wrongWay = drive(world, [[60, 12.9]], { ...compliant, start: [150, 12.9, Math.PI] });
  const clockwise = drive(world, [135, 100, 70, 40].map(ringPoint), {
    ...compliant, start: [...ringPoint(160), Math.atan2(0.94, 0.34)],
  });
  return {
    good: { score: good.score, finished: good.finished, codes: codes(good), reached: good.checkpointIndex },
    fast: { score: fast.score, codes: codes(fast) },
    wrongWay: { codes: codes(wrongWay) },
    clockwise: { codes: codes(clockwise) },
  };
}
