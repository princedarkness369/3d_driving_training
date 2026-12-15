// All endpoints, origin coordinates and simulation parameters.
export const CONFIG = {
  // Used by the geospatial pipeline; the simulator itself reads the compiled JSON.
  overpassUrl: 'https://overpass-api.de/api/interpreter',
  origin: { lat: 29.53205, lon: 35.0063 },
  worldDir: './worlds/',
  defaultScenario: 'aqaba_hammamat_ayla',
  telemetryHz: 10,
  physicsStep: 1 / 60,
  maxFrameStep: 0.05,
  controlTimeoutSec: 0.5,
  vehicle: {
    wheelBase: 2.65, maxSpeed: 19.5, maxReverse: 4.5, accel: 4.2,
    brake: 9.5, drag: 0.18, offRoadDrag: 3.2, maxSteer: 0.58,
  },
  rules: {
    roundaboutLimitKmh: 30, speedToleranceKmh: 3, yieldMaxKmh: 20,
    indicatorDistanceM: 15, cooldownSec: 4, checkpointRadiusM: 8, laneWidthM: 3.6,
  },
  npcCount: { NONE: 0, LOW: 4, MEDIUM: 6 },
};

// Spawn point and sequential checkpoints, in metres from the roundabout centre.
export const SCENARIOS = {
  aqaba_hammamat_ayla: {
    speedLimitKmh: 40,
    spawn: [186, -12.9],
    checkpoints: [[110, -12.9], [30, -12.7], [0, -15], [-15, 0], [0, 15], [40, 12.9], [150, 12.9]],
  },
  aqaba_king_hussein_rush: {
    speedLimitKmh: 40,
    spawn: [-3.6, -125],
    checkpoints: [[-3.6, -60], [-15, 0], [0, 15], [40, 12.9], [140, 12.9]],
  },
  aqaba_corniche_coastal: {
    speedLimitKmh: 50,
    spawn: [-148.6, 54.3],
    checkpoints: [[-98.8, 24.5], [-15, 0], [15, 0], [0, -15], [3.6, -70], [3.6, -125]],
  },
};
