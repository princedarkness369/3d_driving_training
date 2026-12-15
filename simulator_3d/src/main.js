// Bootstrap, input multiplexer and game loop.
import * as THREE from 'three';
import { FlutterBridge } from './bridge/flutter_bridge.js';
import { CameraRig } from './camera/camera_rig.js';
import { CONFIG, SCENARIOS } from './config.js';
import { VehiclePhysics3D } from './physics/vehicle_physics_3d.js';
import { JordanTrafficRules } from './rules/jordan_traffic_rules.js';
import { prepareScenario } from './rules/scenario.js';
import { NpcTraffic } from './world/npc_traffic.js';
import { createCar } from './world/vehicle_mesh.js';
import { buildWorld } from './world/world_builder.js';

const bridge = new FlutterBridge();
const hud = document.getElementById('hud');
const status = document.getElementById('status');

const renderer = new THREE.WebGLRenderer({ antialias: true });
renderer.setPixelRatio(Math.min(window.devicePixelRatio, 1.75));
renderer.shadowMap.enabled = true;
renderer.shadowMap.type = THREE.PCFSoftShadowMap;
document.body.appendChild(renderer.domElement);

let run = null;
let loadToken = 0;
const keys = new Set();
const remote = { throttle: 0, steer: 0, indicator: 'NONE', camera: null, age: Infinity };
let indicator = 'NONE';
let lastMessage = '';

function toggleIndicator(side) {
  indicator = indicator === side ? 'NONE' : side;
}

window.addEventListener('keydown', (event) => {
  keys.add(event.code);
  if (event.repeat || !run) return;
  if (event.code === 'KeyQ') toggleIndicator('LEFT');
  if (event.code === 'KeyE') toggleIndicator('RIGHT');
  if (event.code === 'KeyC') run.cameras.toggle();
});
window.addEventListener('keyup', (event) => keys.delete(event.code));
window.addEventListener('blur', () => keys.clear());

const padWasPressed = {};
function readGamepad() {
  const pad = navigator.getGamepads?.().find((p) => p);
  if (!pad) return { throttle: 0, steer: 0 };
  // Edge-triggered: left bumper, right bumper, Y for camera.
  for (const [button, action] of [
    [4, () => toggleIndicator('LEFT')],
    [5, () => toggleIndicator('RIGHT')],
    [3, () => run?.cameras.toggle()],
  ]) {
    const pressed = Boolean(pad.buttons[button]?.pressed);
    if (pressed && !padWasPressed[button]) action();
    padWasPressed[button] = pressed;
  }
  const axis = pad.axes[0] ?? 0;
  return {
    steer: Math.abs(axis) > 0.08 ? axis : 0,
    throttle: (pad.buttons[7]?.value ?? 0) - (pad.buttons[6]?.value ?? 0),
  };
}

// Keyboard first, then gamepad, then the Flutter host.
function readInput(dt) {
  remote.age += dt;
  const fresh = remote.age < CONFIG.controlTimeoutSec;
  const down = (...codes) => (codes.some((c) => keys.has(c)) ? 1 : 0);
  const keyThrottle = down('KeyW', 'ArrowUp') - down('KeyS', 'ArrowDown');
  const keySteer = down('KeyD', 'ArrowRight') - down('KeyA', 'ArrowLeft');
  const pad = readGamepad();
  return {
    throttle: keyThrottle || pad.throttle || (fresh ? remote.throttle : 0),
    steer: keySteer || pad.steer || (fresh ? remote.steer : 0),
  };
}

bridge.on('CONTROL_INPUT', (payload) => {
  const number = (value) => (Number.isFinite(value) ? Math.max(-1, Math.min(1, value)) : 0);
  remote.throttle = number(payload.throttle);
  remote.steer = number(payload.steer);
  remote.age = 0;
  if (['NONE', 'LEFT', 'RIGHT'].includes(payload.indicator) && payload.indicator !== remote.indicator) {
    remote.indicator = payload.indicator;
    indicator = payload.indicator;
  }
  if (payload.camera_mode && payload.camera_mode !== remote.camera) {
    remote.camera = payload.camera_mode;
    run?.cameras.setMode(payload.camera_mode);
  }
});

bridge.on('INIT_SCENARIO', (payload) => {
  startRun(payload).catch((error) => showStatus(`Could not load the world: ${error.message}`));
});

function showStatus(text) {
  status.textContent = text;
  status.style.display = text ? 'block' : 'none';
}

async function startRun(options) {
  const token = (loadToken += 1);
  const code = SCENARIOS[options.scenario_code] ? options.scenario_code : CONFIG.defaultScenario;
  // Only a plain file name is accepted for the world.
  const file = /^[\w-]+\.json$/.test(options.world_file ?? '') ? options.world_file : 'aqaba_ayla_world.json';
  showStatus('Loading Aqaba world...');
  const response = await fetch(CONFIG.worldDir + file);
  if (!response.ok) throw new Error(`HTTP ${response.status}`);
  const world = await response.json();
  if (token !== loadToken) return;

  const base = { ...SCENARIOS[code] };
  if (Number.isFinite(options.speed_limit_kmh)) base.speedLimitKmh = options.speed_limit_kmh;
  const scenario = prepareScenario(world, base);

  const scene = new THREE.Scene();
  const lighting = buildWorld(scene, world, {
    timeOfDay: options.time_of_day,
    speedLimitKmh: scenario.speedLimitKmh,
  });
  const car = createCar();
  scene.add(car);
  const physics = new VehiclePhysics3D(car, car.userData.frontWheels);
  physics.reset(scenario.spawn[0], scenario.spawn[1], scenario.heading);
  const colors = [0xb91c1c, 0xf1f5f9, 0x475569, 0x15803d, 0xca8a04, 0x7c3aed];
  const traffic = new NpcTraffic(world, CONFIG.npcCount[options.npc_density] ?? CONFIG.npcCount.MEDIUM, (i) => {
    const mesh = createCar(colors[i % colors.length]);
    scene.add(mesh);
    return mesh;
  });
  const rules = new JordanTrafficRules(world, code, scenario, (event) => {
    lastMessage = event.message_en;
    bridge.send('SIM_EVENT', event);
  });
  const cameras = new CameraRig(car);
  cameras.setMode(options.camera_mode);
  cameras.resize(window.innerWidth, window.innerHeight);

  // Checkpoint beacon.
  const beacon = new THREE.Mesh(
    new THREE.TorusGeometry(2.2, 0.15, 8, 32),
    new THREE.MeshBasicMaterial({ color: 0x22c55e }),
  );
  beacon.rotation.x = Math.PI / 2;
  scene.add(beacon);

  indicator = 'NONE';
  remote.indicator = 'NONE';
  remote.camera = options.camera_mode ?? null;
  lastMessage = '';
  run = { scene, lighting, physics, traffic, rules, cameras, car, beacon, accumulator: 0, sinceTelemetry: 0, completed: false, clock: 0 };
  showStatus('');
  hud.style.display = bridge.hosted ? 'none' : 'block';
}

function step(dt) {
  const { physics, traffic, rules } = run;
  const input = rules.finished ? { throttle: 0, steer: 0 } : readInput(dt);
  // After the finish line the car brakes to a stop.
  if (rules.finished) input.throttle = physics.speed > 0.2 ? -1 : 0;
  physics.update(dt, input, rules.isOffRoad(physics.pos.x, physics.pos.z));
  traffic.update(dt, { x: physics.pos.x, z: physics.pos.z });
  rules.update(physics, indicator, dt, traffic.vehicles);
}

let previousTime = performance.now();
function frame(now) {
  requestAnimationFrame(frame);
  // Clamped timestep prevents tunnelling after a stall (NFR-01).
  const dt = Math.min(CONFIG.maxFrameStep, (now - previousTime) / 1000);
  previousTime = now;
  if (!run) return;

  run.accumulator += dt;
  while (run.accumulator >= CONFIG.physicsStep) {
    step(CONFIG.physicsStep);
    run.accumulator -= CONFIG.physicsStep;
  }

  const { physics, rules, cameras, car, beacon } = run;
  run.clock += dt;
  car.userData.setIndicator(indicator, Math.floor(run.clock * 3) % 2 === 0);
  beacon.visible = !rules.finished;
  if (!rules.finished) {
    const [x, z] = rules.checkpoints[rules.checkpointIndex];
    beacon.position.set(x, 0.3, z);
  }
  run.lighting.follow(physics.pos.x, physics.pos.z);
  cameras.update(dt, physics.heading, physics.steerAngle, physics.kmh);
  cameras.render(renderer, run.scene);

  run.sinceTelemetry += dt;
  if (run.sinceTelemetry >= 1 / CONFIG.telemetryHz) {
    run.sinceTelemetry = 0;
    const telemetry = rules.telemetry(physics.kmh);
    if (!run.completed) bridge.send('TELEMETRY_UPDATE', telemetry);
    hud.textContent = [
      `Speed ${telemetry.speed_kmh.toFixed(0)} / ${telemetry.active_speed_limit} km/h`,
      `Zone ${telemetry.zone}   Indicator ${indicator}`,
      `Checkpoint ${telemetry.checkpoint_index}/${telemetry.total_checkpoints}   Score ${rules.score}`,
      'WASD/Arrows drive, Q/E indicators, C camera',
      rules.finished ? 'Run completed' : lastMessage,
    ].join('\n');
  }
  if (rules.finished && !run.completed) {
    run.completed = true;
    bridge.send('RUN_COMPLETED', rules.result());
  }
}

window.addEventListener('resize', () => {
  renderer.setSize(window.innerWidth, window.innerHeight);
  run?.cameras.resize(window.innerWidth, window.innerHeight);
});
renderer.setSize(window.innerWidth, window.innerHeight);
requestAnimationFrame(frame);

if (bridge.hosted) {
  showStatus('Waiting for the scenario...');
} else {
  // Stand-alone browser mode; the scenario can be chosen with ?scenario=code
  const query = new URLSearchParams(window.location.search);
  startRun({
    scenario_code: query.get('scenario') ?? CONFIG.defaultScenario,
    camera_mode: query.get('camera') ?? 'CHASE',
    npc_density: query.get('npc') ?? 'MEDIUM',
    time_of_day: query.get('time') ?? 'DAY',
  }).catch((error) => showStatus(`Could not load the world: ${error.message}`));
}
