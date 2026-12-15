// Procedural Aqaba scene built from aqaba_ayla_world.json (specification 6.1).
import * as THREE from 'three';
import { mainRoundabout, nearestOnRoad, roadsAt } from '../rules/road_geometry.js';

const CURB_HEIGHT = 0.18;
const material = (color, extra = {}) =>
  new THREE.MeshStandardMaterial({ color, roughness: 0.9, side: THREE.DoubleSide, ...extra });

// Asphalt ribbon along a polyline, with averaged normals at the joints.
function ribbon(points, width, y) {
  const vertices = [];
  const indices = [];
  points.forEach((point, i) => {
    const a = points[Math.max(0, i - 1)];
    const b = points[Math.min(points.length - 1, i + 1)];
    const length = Math.hypot(b.x - a.x, b.z - a.z) || 1;
    const nx = -(b.z - a.z) / length;
    const nz = (b.x - a.x) / length;
    vertices.push(point.x + (nx * width) / 2, y, point.z + (nz * width) / 2);
    vertices.push(point.x - (nx * width) / 2, y, point.z - (nz * width) / 2);
    if (i > 0) {
      const base = (i - 1) * 2;
      indices.push(base, base + 1, base + 2, base + 1, base + 3, base + 2);
    }
  });
  const geometry = new THREE.BufferGeometry();
  geometry.setAttribute('position', new THREE.Float32BufferAttribute(vertices, 3));
  geometry.setIndex(indices);
  geometry.computeVertexNormals();
  return geometry;
}

// Walk a polyline in fixed steps, calling visit(x, z, dirX, dirZ, index).
function walk(points, step, visit) {
  let index = 0;
  let carried = 0;
  for (let i = 1; i < points.length; i += 1) {
    const a = points[i - 1];
    const b = points[i];
    const length = Math.hypot(b.x - a.x, b.z - a.z);
    if (!length) continue;
    const dx = (b.x - a.x) / length;
    const dz = (b.z - a.z) / length;
    for (; carried < length; carried += step) {
      visit(a.x + dx * carried, a.z + dz * carried, dx, dz, index);
      index += 1;
    }
    carried -= length;
  }
}

function instanced(scene, size, color, items, y) {
  if (!items.length) return;
  const mesh = new THREE.InstancedMesh(new THREE.BoxGeometry(...size), material(color), items.length);
  const dummy = new THREE.Object3D();
  items.forEach(([x, z, dx, dz], i) => {
    dummy.position.set(x, y, z);
    dummy.rotation.y = Math.atan2(dx, dz);
    dummy.updateMatrix();
    mesh.setMatrixAt(i, dummy.matrix);
  });
  mesh.receiveShadow = true;
  scene.add(mesh);
}

function buildRoads(scene, roads) {
  const curbs = [];
  const edges = [];
  const dashes = [];
  const insideOther = (road, x, z) => roadsAt(roads, x, z, -0.1).some((hit) => hit.road !== road);

  roads.forEach((road, order) => {
    const mesh = new THREE.Mesh(ribbon(road.points, road.width, 0.02 + (order % 20) * 0.0005), material(0x2f3238));
    mesh.receiveShadow = true;
    scene.add(mesh);

    const lanes = Math.max(1, Math.round(road.width / 3.6));
    walk(road.points, 2, (x, z, dx, dz, index) => {
      const nx = -dz;
      const nz = dx;
      for (const side of [-1, 1]) {
        const at = (offset) => [x + nx * side * offset, z + nz * side * offset];
        // No kerb or edge line where another road joins.
        const [cx, cz] = at(road.width / 2 + 0.15);
        if (!insideOther(road, cx, cz)) curbs.push([cx, cz, dx, dz]);
        const [ex, ez] = at(road.width / 2 - 0.2);
        if (!insideOther(road, ex, ez)) edges.push([ex, ez, dx, dz]);
      }
      if (index % 3 !== 0) return;
      for (let lane = 1; lane < lanes; lane += 1) {
        const offset = -road.width / 2 + (road.width / lanes) * lane;
        const lx = x + nx * offset;
        const lz = z + nz * offset;
        if (!insideOther(road, lx, lz)) dashes.push([lx, lz, dx, dz]);
      }
    });
  });

  instanced(scene, [0.3, CURB_HEIGHT, 2.05], 0xb8b8b0, curbs, CURB_HEIGHT / 2);
  instanced(scene, [0.12, 0.01, 2.05], 0xe8b700, edges, 0.036);
  instanced(scene, [0.14, 0.01, 2.4], 0xf5f5f5, dashes, 0.037);
}

function palm(scene, x, z) {
  const trunk = new THREE.Mesh(new THREE.CylinderGeometry(0.14, 0.24, 4.5, 8), material(0x8b5a2b));
  trunk.position.set(x, 2.25, z);
  trunk.castShadow = true;
  scene.add(trunk);
  const leaf = material(0x2e7d32);
  for (let i = 0; i < 7; i += 1) {
    const frond = new THREE.Mesh(new THREE.ConeGeometry(0.35, 2.4, 4), leaf);
    const angle = (i / 7) * Math.PI * 2;
    frond.position.set(x + Math.cos(angle), 4.45, z + Math.sin(angle));
    frond.rotation.z = Math.PI / 2 + 0.25;
    frond.rotation.y = -angle + Math.PI;
    frond.scale.z = 0.25;
    frond.castShadow = true;
    scene.add(frond);
  }
}

function buildRoundabout(scene, ring) {
  const radius = Math.min(10, ring.inner - 0.3);
  const cylinder = (r, h, y, color, extra) => {
    const mesh = new THREE.Mesh(new THREE.CylinderGeometry(r, r, h, 48), material(color, extra));
    mesh.position.y = y;
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    scene.add(mesh);
  };
  cylinder(radius, CURB_HEIGHT, CURB_HEIGHT / 2, 0xb8b8b0);
  cylinder(radius - 0.3, 0.04, CURB_HEIGHT + 0.02, 0x3f8f3a);
  // Tiered fountain at the origin.
  [[3.2, 0.5, 0.45], [1.8, 0.4, 1.15], [0.9, 0.3, 1.8]].forEach(([r, h, y]) => {
    cylinder(r, h, y, 0xd9d2c0);
    cylinder(r - 0.2, 0.06, y + h / 2 + 0.02, 0x38bdf8, { roughness: 0.15, metalness: 0.3 });
  });
  cylinder(0.12, 1.2, 2.4, 0xbfe9ff, { transparent: true, opacity: 0.6 });
  for (let i = 0; i < 10; i += 1) {
    const angle = (i / 10) * Math.PI * 2;
    palm(scene, Math.cos(angle) * (radius - 1.5), Math.sin(angle) * (radius - 1.5));
  }
}

function buildBuildings(scene, buildings) {
  const colors = [0xe8dcc4, 0xd9c3a0, 0xf1ebe0, 0xc9a98a];
  const materials = colors.map((c) => material(c));
  buildings.forEach((building, i) => {
    // Shape Y is -Z, so that extrusion rotates to point upwards.
    const shape = new THREE.Shape(building.footprint.map((p) => new THREE.Vector2(p.x, -p.z)));
    const geometry = new THREE.ExtrudeGeometry(shape, { depth: building.height, bevelEnabled: false });
    geometry.rotateX(-Math.PI / 2);
    const mesh = new THREE.Mesh(geometry, materials[i % materials.length]);
    mesh.castShadow = true;
    mesh.receiveShadow = true;
    scene.add(mesh);
  });
}

function buildSea(scene, coastline) {
  const coast = coastline.flat().sort((a, b) => a.x - b.x);
  if (coast.length < 2) return;
  const outline = [
    ...coast,
    { x: coast[coast.length - 1].x, z: 1200 },
    { x: -1200, z: 1200 },
    { x: -1200, z: coast[0].z },
  ];
  const geometry = new THREE.ShapeGeometry(
    new THREE.Shape(outline.map((p) => new THREE.Vector2(p.x, -p.z))),
  );
  geometry.rotateX(-Math.PI / 2);
  const sea = new THREE.Mesh(geometry, material(0x1565a0, { roughness: 0.2, metalness: 0.35 }));
  sea.position.y = -0.04;
  scene.add(sea);
}

function signTexture(kind, label) {
  const canvas = document.createElement('canvas');
  canvas.width = canvas.height = 128;
  const c = canvas.getContext('2d');
  if (kind === 'yield') {
    c.beginPath();
    c.moveTo(6, 12);
    c.lineTo(122, 12);
    c.lineTo(64, 116);
    c.closePath();
    c.fillStyle = '#ffffff';
    c.fill();
    c.lineWidth = 11;
    c.strokeStyle = '#c1121f';
    c.stroke();
  } else if (kind === 'speed') {
    c.beginPath();
    c.arc(64, 64, 55, 0, Math.PI * 2);
    c.fillStyle = '#ffffff';
    c.fill();
    c.lineWidth = 13;
    c.strokeStyle = '#c1121f';
    c.stroke();
    c.fillStyle = '#111111';
    c.font = 'bold 56px sans-serif';
    c.textAlign = 'center';
    c.textBaseline = 'middle';
    c.fillText(label, 64, 68);
  } else {
    c.fillStyle = '#1d4ed8';
    c.fillRect(4, 4, 120, 120);
    c.fillStyle = '#ffffff';
    c.beginPath();
    [[64, 14], [102, 62], [78, 62], [78, 114], [50, 114], [50, 62], [26, 62]]
      .forEach(([x, y], i) => (i ? c.lineTo(x, y) : c.moveTo(x, y)));
    c.fill();
  }
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  return texture;
}

// A sign facing traffic that travels in direction (dx, dz).
function addSign(scene, texture, x, z, dx, dz) {
  const post = new THREE.Mesh(new THREE.CylinderGeometry(0.06, 0.06, 2.3, 8), material(0x777777));
  post.position.set(x, 1.15, z);
  scene.add(post);
  const face = new THREE.Mesh(
    new THREE.PlaneGeometry(1.1, 1.1),
    new THREE.MeshBasicMaterial({ map: texture, transparent: true, side: THREE.FrontSide }),
  );
  face.position.set(x - dx * 0.08, 2.55, z - dz * 0.08);
  face.rotation.y = Math.atan2(-dx, -dz);
  scene.add(face);
}

function buildSigns(scene, roads, ring, speedLimit) {
  const textures = {
    yield: signTexture('yield'),
    ring: signTexture('speed', '30'),
    street: signTexture('speed', String(speedLimit)),
    oneway: signTexture('oneway'),
  };
  // Right-hand side of a driver heading (dx, dz).
  const beside = (road, x, z, dx, dz) => [x - dz * (road.width / 2 + 0.9), z + dx * (road.width / 2 + 0.9)];

  for (const road of roads.filter((r) => !r.roundabout)) {
    const directions = road.oneway ? [road.points] : [road.points, [...road.points].reverse()];
    for (const points of directions) {
      let placedYield = false;
      let previous = null;
      walk(points, 2, (x, z, dx, dz, index) => {
        const radius = Math.hypot(x, z);
        if (ring && !placedYield && previous !== null) {
          if (previous > ring.outer + 4 && radius <= ring.outer + 4) {
            addSign(scene, textures.yield, ...beside(road, x, z, dx, dz), dx, dz);
            addSign(scene, textures.ring, ...beside(road, x - dx * 12, z - dz * 12, dx, dz), dx, dz);
            placedYield = true;
          }
        }
        previous = radius;
        if (index % 50 === 10 && (!ring || radius > ring.outer + 25)) {
          addSign(scene, textures.street, ...beside(road, x, z, dx, dz), dx, dz);
        }
        if (road.oneway && index % 50 === 30) {
          addSign(scene, textures.oneway, ...beside(road, x, z, dx, dz), dx, dz);
        }
      });
    }
  }
}

export function buildWorld(scene, world, { timeOfDay = 'DAY', speedLimitKmh = 40 } = {}) {
  const sunset = timeOfDay === 'SUNSET';
  scene.background = new THREE.Color(sunset ? 0xf2a65a : 0x87ceeb);
  scene.fog = new THREE.Fog(scene.background, 180, 750);
  scene.add(new THREE.HemisphereLight(sunset ? 0xffc38b : 0x87ceeb, 0xe2c799, sunset ? 1.0 : 1.3));

  const sun = new THREE.DirectionalLight(sunset ? 0xff9a56 : 0xffffff, sunset ? 1.6 : 2.0);
  sun.castShadow = true;
  sun.shadow.mapSize.set(2048, 2048);
  Object.assign(sun.shadow.camera, { left: -60, right: 60, top: 60, bottom: -60, far: 250 });
  sun.shadow.bias = -0.0005;
  scene.add(sun, sun.target);

  const ground = new THREE.Mesh(new THREE.PlaneGeometry(3000, 3000), material(0xd9bf8c));
  ground.rotation.x = -Math.PI / 2;
  ground.position.y = -0.08;
  ground.receiveShadow = true;
  scene.add(ground);

  const ring = mainRoundabout(world.roads);
  buildSea(scene, world.coastline ?? []);
  buildRoads(scene, world.roads);
  if (ring) buildRoundabout(scene, ring);
  buildBuildings(scene, world.buildings);
  buildSigns(scene, world.roads, ring, speedLimitKmh);

  // Palms along the streets near the roundabout.
  for (const road of world.roads.filter((r) => !r.roundabout)) {
    walk(road.points, 18, (x, z, dx, dz) => {
      const px = x + dz * (road.width / 2 + 2.2);
      const pz = z - dx * (road.width / 2 + 2.2);
      const clear = world.roads.every((r) => nearestOnRoad(r, px, pz).distance > r.width / 2 + 1);
      if (clear && Math.hypot(px, pz) < 130) palm(scene, px, pz);
    });
  }

  return {
    // The shadow frustum follows the car.
    follow(x, z) {
      sun.position.set(x + (sunset ? 90 : 35), sunset ? 35 : 110, z + 30);
      sun.target.position.set(x, 0, z);
    },
  };
}
