// Autonomous vehicles with a 12 m forward proximity sensor (specification 6.3).
import { mainRoundabout } from '../rules/road_geometry.js';

const SENSOR_M = 12;
const STOP_GAP_M = 5.5;

function measure(points) {
  const lengths = [0];
  for (let i = 1; i < points.length; i += 1) {
    lengths.push(lengths[i - 1] + Math.hypot(points[i].x - points[i - 1].x, points[i].z - points[i - 1].z));
  }
  return { points, lengths, total: lengths[lengths.length - 1] };
}

function sample(path, distance) {
  let i = 1;
  while (i < path.points.length - 1 && path.lengths[i] < distance) i += 1;
  const a = path.points[i - 1];
  const b = path.points[i];
  const span = path.lengths[i] - path.lengths[i - 1] || 1;
  const t = (distance - path.lengths[i - 1]) / span;
  return {
    x: a.x + (b.x - a.x) * t,
    z: a.z + (b.z - a.z) * t,
    heading: Math.atan2(-(b.z - a.z), b.x - a.x),
  };
}

export class NpcTraffic {
  constructor(world, count, createMesh = null) {
    const ring = mainRoundabout(world.roads);
    this.ringOuter = ring ? ring.outer : 0;
    const avenues = world.roads
      .filter((r) => !r.roundabout)
      .map((r) => ({ road: r, path: measure(r.points) }))
      .filter((item) => item.path.total > 60)
      .sort((a, b) => b.path.total - a.path.total)
      .slice(0, 3);
    const ringPath = ring && measure(Array.from({ length: 73 }, (_, i) => {
      const angle = (i / 72) * Math.PI * 2; // counter-clockwise
      return { x: ring.radius * Math.cos(angle), z: -ring.radius * Math.sin(angle) };
    }));

    this.vehicles = [];
    for (let i = 0; i < count; i += 1) {
      const useRing = ringPath && (i % 2 === 0 || !avenues.length);
      let path = ringPath;
      let offset = 0;
      if (!useRing) {
        const { road, path: base } = avenues[Math.floor(i / 2) % avenues.length];
        path = base;
        // On two-way roads keep to the right of the centreline.
        offset = road.oneway ? 0 : road.width / 4;
      }
      this.vehicles.push({
        path, offset, distance: (path.total * (i + 0.5)) / count, speed: 0,
        cruise: useRing ? 5.5 : 8.5, x: 0, z: 0, heading: 0, inRoundabout: false,
        mesh: createMesh ? createMesh(i) : null,
      });
    }
    this.vehicles.forEach((v) => this.place(v));
  }

  place(vehicle) {
    const at = sample(vehicle.path, vehicle.distance);
    vehicle.x = at.x + Math.sin(at.heading) * vehicle.offset;
    vehicle.z = at.z + Math.cos(at.heading) * vehicle.offset;
    vehicle.heading = at.heading;
    vehicle.inRoundabout = Math.hypot(vehicle.x, vehicle.z) <= this.ringOuter;
    if (vehicle.mesh) {
      vehicle.mesh.position.set(vehicle.x, 0, vehicle.z);
      vehicle.mesh.rotation.y = vehicle.heading - Math.PI / 2;
    }
  }

  // Distance to the closest obstacle ahead, within the sensor cone.
  gapAhead(vehicle, obstacles) {
    const fx = Math.cos(vehicle.heading);
    const fz = -Math.sin(vehicle.heading);
    let gap = Infinity;
    for (const other of obstacles) {
      if (other === vehicle) continue;
      const dx = other.x - vehicle.x;
      const dz = other.z - vehicle.z;
      const ahead = dx * fx + dz * fz;
      const lateral = Math.abs(dx * -fz + dz * fx);
      if (ahead > 0 && ahead < SENSOR_M && lateral < 2.6) gap = Math.min(gap, ahead);
    }
    return gap;
  }

  update(dt, player) {
    const obstacles = [...this.vehicles, player];
    for (const vehicle of this.vehicles) {
      const gap = this.gapAhead(vehicle, obstacles);
      const factor = Math.max(0, Math.min(1, (gap - STOP_GAP_M) / (SENSOR_M - STOP_GAP_M)));
      const target = vehicle.cruise * factor;
      const rate = target < vehicle.speed ? 8 : 2.5;
      vehicle.speed += Math.max(-rate * dt, Math.min(rate * dt, target - vehicle.speed));
      vehicle.distance = (vehicle.distance + vehicle.speed * dt) % vehicle.path.total;
      this.place(vehicle);
    }
  }
}
