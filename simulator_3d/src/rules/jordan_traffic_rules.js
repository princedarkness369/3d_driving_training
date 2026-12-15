// Jordanian traffic rules, evaluated every physics step (specification 7.1).
import { CONFIG } from '../config.js';
import { mainRoundabout, roadsAt } from './road_geometry.js';

const RULES = CONFIG.rules;

export const VIOLATIONS = {
  OFF_ROAD: [10, 'You left the road and hit the kerb', 'خرجت عن الطريق واصطدمت بالرصيف'],
  NPC_COLLISION: [10, 'Collision with another vehicle', 'حدث تصادم مع مركبة أخرى'],
  OVERSPEED: [10, 'Speed limit exceeded', 'تجاوزت السرعة المحددة'],
  YIELD_SPEED_EXCEEDED: [10, 'Entered Ayla Roundabout above 20 km/h without yielding', 'دخلت دوار أيلة بسرعة عالية دون إعطاء أفضلية المرور'],
  YIELD_CUTOFF: [10, 'You cut off a vehicle inside the roundabout', 'لم تعط الأولوية لمركبة داخل الدوار'],
  ROUNDABOUT_DIRECTION: [15, 'Wrong direction: circulate counter-clockwise', 'اتجاه خاطئ، الدوران عكس عقارب الساعة'],
  WRONG_WAY: [15, 'You are driving against a one-way street', 'أنت تسير عكس اتجاه شارع ذي اتجاه واحد'],
  MISSING_INDICATOR: [5, 'Use your turn signal', 'استخدم الغماز قبل الانعطاف'],
};

const NOTICES = {
  APPROACH_ROUNDABOUT: ['INFO', 'Approaching Ayla Roundabout. Reduce speed below 20 km/h and yield.', 'تقترب من دوار أيلة، خفف السرعة لأقل من عشرين وأعط الأولوية'],
  YIELD_OK: ['POSITIVE', 'Well done. Proper right of way at the roundabout entrance.', 'أحسنت، التزمت بأولوية المرور عند مدخل الدوار'],
  CHECKPOINT: ['INFO', 'Checkpoint reached', 'وصلت إلى نقطة المرور'],
};

export class JordanTrafficRules {
  constructor(world, scenarioCode, scenario, onEvent = () => {}) {
    this.roads = world.roads;
    this.roundabout = mainRoundabout(world.roads);
    this.scenarioCode = scenarioCode;
    this.speedLimitKmh = scenario.speedLimitKmh;
    this.checkpoints = scenario.checkpoints;
    this.onEvent = onEvent;
    this.violations = [];
    this.checkpointIndex = 0;
    this.elapsed = 0;
    this.odometer = 0;
    this.lastSignal = { LEFT: -Infinity, RIGHT: -Infinity };
    this.cooldownUntil = {};
    this.active = {};
    this.previousRadius = null;
    this.previousLane = null;
    this.zone = 'STREET';
    this.activeLimit = scenario.speedLimitKmh;
  }

  get finished() { return this.checkpointIndex >= this.checkpoints.length; }

  get score() {
    return Math.max(0, 100 - this.violations.reduce((sum, v) => sum + v.penalty, 0));
  }

  isOffRoad(x, z) {
    // The central island is never road, whatever capsule overlaps it.
    if (this.roundabout && Math.hypot(x, z) < this.roundabout.inner - 0.3) return true;
    return roadsAt(this.roads, x, z).length === 0;
  }

  update(vehicle, indicator, dt, npcs = []) {
    if (this.finished) return;
    this.elapsed += dt;
    this.odometer += Math.abs(vehicle.speed) * dt;
    if (indicator === 'LEFT' || indicator === 'RIGHT') this.lastSignal[indicator] = this.odometer;

    const { x, z } = vehicle.pos;
    const vx = Math.cos(vehicle.heading) * vehicle.speed;
    const vz = -Math.sin(vehicle.heading) * vehicle.speed;
    const kmh = Math.abs(vehicle.speed) * 3.6;
    const radius = Math.hypot(x, z);
    const offRoad = this.isOffRoad(x, z);
    const ring = this.roundabout;
    const nearRing = ring !== null && radius <= ring.outer + 0.5;

    this.zone = offRoad ? 'OFFROAD' : nearRing ? 'ROUNDABOUT' : 'STREET';
    this.activeLimit = nearRing
      ? Math.min(RULES.roundaboutLimitKmh, this.speedLimitKmh)
      : this.speedLimitKmh;

    this.risingEdge('OFF_ROAD', offRoad && kmh > 3, kmh);
    this.risingEdge('OVERSPEED', kmh > this.activeLimit + RULES.speedToleranceKmh, kmh);
    this.risingEdge('NPC_COLLISION', npcs.some((n) => Math.hypot(n.x - x, n.z - z) < 2.4), kmh);

    if (ring) this.checkRoundabout(x, z, vx, vz, radius, kmh, npcs);
    if (!offRoad && !nearRing) this.checkStreet(x, z, vx, vz, vehicle.speed);
    else this.previousLane = null;
    this.previousRadius = radius;

    const [cx, cz] = this.checkpoints[this.checkpointIndex];
    if (Math.hypot(x - cx, z - cz) <= RULES.checkpointRadiusM) {
      this.checkpointIndex += 1;
      this.notice('CHECKPOINT');
    }
  }

  checkRoundabout(x, z, vx, vz, radius, kmh, npcs) {
    const ring = this.roundabout;
    const line = ring.outer + 1.5;
    const previous = this.previousRadius;
    if (previous !== null) {
      if (previous > line + 33 && radius <= line + 33) this.notice('APPROACH_ROUNDABOUT');
      // Sign-change crossing of the yield line.
      if (previous > line && radius <= line) {
        const cutOff = npcs.some(
          (n) => n.inRoundabout && n.speed > 1 && Math.hypot(n.x - x, n.z - z) < 9,
        );
        if (kmh > RULES.yieldMaxKmh) this.violate('YIELD_SPEED_EXCEEDED', kmh);
        else if (cutOff) this.violate('YIELD_CUTOFF', kmh);
        else this.notice('YIELD_OK');
        if (!this.signalled('LEFT') && !this.signalled('RIGHT')) {
          this.violate('MISSING_INDICATOR', kmh, 'ROUNDABOUT_ENTRY');
        }
      } else if (previous <= line && radius > line && !this.signalled('RIGHT')) {
        this.violate('MISSING_INDICATOR', kmh, 'ROUNDABOUT_EXIT');
      }
    }
    if (radius >= ring.inner && radius <= ring.outer) {
      // Positive means counter-clockwise seen from above (north is -Z).
      const counterClockwise = (z * vx - x * vz) / radius;
      if (counterClockwise < -2.0) this.violateWithCooldown('ROUNDABOUT_DIRECTION', kmh);
    }
  }

  checkStreet(x, z, vx, vz, speed) {
    const containing = roadsAt(this.roads, x, z).filter(({ road }) => !road.roundabout);
    if (!containing.length) return;
    const against = containing.every(
      ({ road, hit }) => road.oneway && vx * hit.dirX + vz * hit.dirZ < -2.0,
    );
    if (against) this.violateWithCooldown('WRONG_WAY', Math.abs(speed) * 3.6);

    // Lane changes are checked on wide multi-lane roads only.
    const [{ road, hit }] = containing;
    const aligned = Math.abs(vx * hit.dirX + vz * hit.dirZ) > 0.95 * Math.abs(speed);
    if (containing.length !== 1 || road.width < 14 || !aligned || Math.abs(speed) < 2) {
      this.previousLane = null;
      return;
    }
    const offset = (x - hit.x) * -hit.dirZ + (z - hit.z) * hit.dirX;
    const lane = Math.floor((offset + road.width / 2) / RULES.laneWidthM);
    const previous = this.previousLane;
    if (previous && previous.road === road.id && previous.lane !== lane
        && !this.signalled('LEFT') && !this.signalled('RIGHT')) {
      this.violate('MISSING_INDICATOR', Math.abs(speed) * 3.6, 'LANE_CHANGE');
    }
    this.previousLane = { road: road.id, lane };
  }

  signalled(side) {
    return this.odometer - this.lastSignal[side] <= RULES.indicatorDistanceM;
  }

  risingEdge(code, condition, kmh) {
    if (condition && !this.active[code]) this.violate(code, kmh);
    this.active[code] = condition;
  }

  violateWithCooldown(code, kmh) {
    if (this.elapsed < (this.cooldownUntil[code] ?? 0)) return;
    this.cooldownUntil[code] = this.elapsed + RULES.cooldownSec;
    this.violate(code, kmh);
  }

  violate(code, kmh, zone = this.zone) {
    const [penalty, messageEn, messageAr] = VIOLATIONS[code];
    const at = Math.round(this.elapsed * 10) / 10;
    this.violations.push({
      code, at_second: at, speed_kmh: Math.round(kmh * 10) / 10, zone, penalty,
    });
    this.onEvent({
      severity: 'VIOLATION', code, message_en: messageEn, message_ar: messageAr,
      penalty, timestamp_sec: at,
    });
  }

  notice(code) {
    const [severity, messageEn, messageAr] = NOTICES[code];
    this.onEvent({
      severity, code, message_en: messageEn, message_ar: messageAr,
      penalty: 0, timestamp_sec: Math.round(this.elapsed * 10) / 10,
    });
  }

  telemetry(kmh) {
    return {
      speed_kmh: Math.round(kmh * 10) / 10,
      active_speed_limit: this.activeLimit,
      zone: this.zone,
      checkpoint_index: this.checkpointIndex,
      total_checkpoints: this.checkpoints.length,
      elapsed_seconds: Math.round(this.elapsed * 10) / 10,
    };
  }

  result() {
    const collisions = this.violations.filter(
      (v) => v.code === 'OFF_ROAD' || v.code === 'NPC_COLLISION',
    ).length;
    return {
      scenario_code: this.scenarioCode,
      score: this.score,
      duration_seconds: Math.max(1, Math.round(this.elapsed)),
      collisions_count: collisions,
      rules_violated: this.violations.length - collisions,
      violations_detail: this.violations,
    };
  }
}
