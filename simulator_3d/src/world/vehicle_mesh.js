// Procedural sedan facing -Z, with an interior for the cockpit camera.
import * as THREE from 'three';

function box(w, h, d, color, x, y, z, parent, options = {}) {
  const mesh = new THREE.Mesh(
    new THREE.BoxGeometry(w, h, d),
    new THREE.MeshStandardMaterial({ color, roughness: 0.5, metalness: 0.2, ...options }),
  );
  mesh.position.set(x, y, z);
  mesh.castShadow = true;
  parent.add(mesh);
  return mesh;
}

function createWheel(x, z, parent) {
  const pivot = new THREE.Group();
  pivot.position.set(x, 0.34, z);
  const tyre = new THREE.Mesh(
    new THREE.CylinderGeometry(0.34, 0.34, 0.24, 20),
    new THREE.MeshStandardMaterial({ color: 0x111111, roughness: 0.9 }),
  );
  tyre.rotation.z = Math.PI / 2;
  tyre.castShadow = true;
  pivot.add(tyre);
  parent.add(pivot);
  return pivot;
}

export function createCar(color = 0x1a4d8f) {
  const car = new THREE.Group();
  box(1.8, 0.55, 4.3, color, 0, 0.62, 0, car);

  const exterior = new THREE.Group();
  box(1.66, 0.5, 2.1, 0x9fc9e8, 0, 1.13, 0.25, exterior, { transparent: true, opacity: 0.75 });
  box(1.7, 0.09, 1.8, color, 0, 1.43, 0.3, exterior);
  car.add(exterior);

  const frontWheels = [createWheel(-0.86, -1.32, car), createWheel(0.86, -1.32, car)];
  createWheel(-0.86, 1.32, car);
  createWheel(0.86, 1.32, car);

  const lamps = { LEFT: [], RIGHT: [] };
  for (const [side, x] of [['LEFT', -0.78], ['RIGHT', 0.78]]) {
    for (const z of [-2.16, 2.16]) {
      lamps[side].push(box(0.2, 0.12, 0.04, 0x5a3a00, x, 0.72, z, car, { emissive: 0x000000 }));
    }
  }
  for (const x of [-0.5, 0.5]) box(0.3, 0.1, 0.04, 0xb91c1c, x, 0.72, 2.16, car);

  const interior = new THREE.Group();
  interior.visible = false;
  box(1.66, 0.22, 0.4, 0x1e293b, 0, 0.9, -0.75, interior);
  for (const x of [-0.84, 0.84]) box(0.07, 0.75, 0.07, 0x111827, x, 1.2, -0.7, interior);
  box(1.75, 0.07, 0.12, 0x111827, 0, 1.57, -0.65, interior);

  const column = new THREE.Group();
  column.position.set(-0.35, 0.94, -0.48);
  column.rotation.x = -0.35;
  const steeringWheel = new THREE.Group();
  steeringWheel.add(new THREE.Mesh(
    new THREE.TorusGeometry(0.17, 0.022, 10, 32),
    new THREE.MeshStandardMaterial({ color: 0x0b0f19 }),
  ));
  box(0.32, 0.03, 0.02, 0x0b0f19, 0, 0, 0, steeringWheel);
  column.add(steeringWheel);
  interior.add(column);

  const canvas = document.createElement('canvas');
  canvas.width = 128;
  canvas.height = 64;
  const context = canvas.getContext('2d');
  const texture = new THREE.CanvasTexture(canvas);
  texture.colorSpace = THREE.SRGBColorSpace;
  const dial = new THREE.Mesh(
    new THREE.PlaneGeometry(0.24, 0.12),
    new THREE.MeshBasicMaterial({ map: texture }),
  );
  dial.position.set(-0.35, 1.09, -0.6);
  interior.add(dial);
  car.add(interior);

  let shownSpeed = -1;
  car.userData = {
    frontWheels,
    setCockpit(enabled) {
      exterior.visible = !enabled;
      interior.visible = enabled;
    },
    updateInterior(steerAngle, kmh) {
      steeringWheel.rotation.z = steerAngle * 4;
      const speed = Math.round(kmh);
      if (speed === shownSpeed) return;
      shownSpeed = speed;
      context.fillStyle = '#0F172A';
      context.fillRect(0, 0, 128, 64);
      context.fillStyle = '#38BDF8';
      context.font = 'bold 38px sans-serif';
      context.textAlign = 'center';
      context.fillText(String(speed), 64, 40);
      context.font = '14px sans-serif';
      context.fillText('km/h', 64, 58);
      texture.needsUpdate = true;
    },
    setIndicator(side, lit) {
      for (const [name, meshes] of Object.entries(lamps)) {
        const on = name === side && lit;
        meshes.forEach((m) => m.material.emissive.setHex(on ? 0xffa500 : 0x000000));
      }
    },
  };
  return car;
}
