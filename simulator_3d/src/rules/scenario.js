// Place a scenario on the loaded world and compute the starting heading.
import { nearestOnRoad, roadsAt } from './road_geometry.js';

export function prepareScenario(world, scenario) {
  // Hand-set coordinates match the built-in data. With live OpenStreetMap
  // geometry, move any point that is off the road onto the nearest road.
  const snap = ([x, z]) => {
    if (world.meta?.source !== 'openstreetmap' || roadsAt(world.roads, x, z).length) return [x, z];
    let best = null;
    for (const road of world.roads) {
      const hit = nearestOnRoad(road, x, z);
      if (!best || hit.distance < best.distance) best = hit;
    }
    return [best.x, best.z];
  };
  const spawn = snap(scenario.spawn);
  const checkpoints = scenario.checkpoints.map(snap);
  const [tx, tz] = checkpoints[0];
  return {
    ...scenario,
    spawn,
    checkpoints,
    heading: Math.atan2(-(tz - spawn[1]), tx - spawn[0]),
  };
}
