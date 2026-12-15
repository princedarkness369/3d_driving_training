// Analytical geometry on the road polylines. North is -Z.

export function projectToSegment(px, pz, a, b) {
  const dx = b.x - a.x;
  const dz = b.z - a.z;
  const length2 = dx * dx + dz * dz;
  const t = length2 === 0 ? 0 : Math.max(0, Math.min(1, ((px - a.x) * dx + (pz - a.z) * dz) / length2));
  const x = a.x + t * dx;
  const z = a.z + t * dz;
  const length = Math.sqrt(length2) || 1;
  return { x, z, distance: Math.hypot(px - x, pz - z), dirX: dx / length, dirZ: dz / length };
}

export function nearestOnRoad(road, px, pz) {
  let best = null;
  for (let i = 1; i < road.points.length; i += 1) {
    const hit = projectToSegment(px, pz, road.points[i - 1], road.points[i]);
    if (!best || hit.distance < best.distance) best = hit;
  }
  return best;
}

// Roads whose capsule (centreline widened by half the width) contains the point.
export function roadsAt(roads, px, pz, margin = 0.2) {
  const found = [];
  for (const road of roads) {
    const hit = nearestOnRoad(road, px, pz);
    if (hit && hit.distance <= road.width / 2 + margin) found.push({ road, hit });
  }
  return found;
}

// The roundabout at the world origin, or null if the data has none.
export function mainRoundabout(roads) {
  const radii = [];
  let width = 0;
  for (const road of roads.filter((r) => r.roundabout)) {
    const near = road.points.map((p) => Math.hypot(p.x, p.z)).filter((r) => r < 60);
    if (near.length) {
      radii.push(...near);
      width = Math.max(width, road.width);
    }
  }
  if (!radii.length) return null;
  const radius = radii.reduce((sum, r) => sum + r, 0) / radii.length;
  return { radius, width, inner: radius - width / 2, outer: radius + width / 2 };
}
