// 3D Kinematic Bicycle Model with suspension pitch/roll (specification 6.2).
import { CONFIG } from '../config.js';

const clamp = (value, min, max) => Math.max(min, Math.min(max, value));

export class VehiclePhysics3D {
  constructor(carMesh = null, frontWheels = [], params = CONFIG.vehicle) {
    this.mesh = carMesh;
    this.frontWheels = frontWheels;
    this.params = params;
    this.reset(186.0, -12.9, Math.PI);
  }

  reset(x, z, heading) {
    this.pos = { x, z };
    this.heading = heading;
    this.speed = 0;
    this.steerAngle = 0;
    this.pitch = 0;
    this.roll = 0;
    this.syncMesh();
  }

  update(dt, input, isOffRoad) {
    const p = this.params;
    const throttle = clamp(input.throttle, -1, 1);
    const targetSteer = -clamp(input.steer, -1, 1) * p.maxSteer;

    // Progressive steering interpolation
    this.steerAngle += (targetSteer - this.steerAngle) * Math.min(1, dt * 10);

    // Longitudinal forces
    let accelApplied = 0;
    if (throttle > 0) {
      accelApplied = (this.speed < 0 ? p.brake : p.accel) * throttle;
    } else if (throttle < 0) {
      accelApplied = (this.speed > 0 ? p.brake : p.accel * 0.55) * throttle;
    } else {
      const rolling = 1.2 * dt;
      if (Math.abs(this.speed) <= rolling) this.speed = 0;
      else this.speed -= Math.sign(this.speed) * rolling;
    }

    this.speed += accelApplied * dt;
    this.speed -= this.speed * p.drag * dt;
    if (isOffRoad) {
      this.speed -= this.speed * p.offRoadDrag * dt;
      this.speed = clamp(this.speed, -2.0, 4.5);
    } else {
      this.speed = clamp(this.speed, -p.maxReverse, p.maxSpeed);
    }

    // Kinematic bicycle steering equation
    const angularVel = (this.speed / p.wheelBase) * Math.tan(this.steerAngle);
    this.heading += angularVel * dt;

    // Semi-implicit Euler position integration
    this.pos.x += Math.cos(this.heading) * this.speed * dt;
    this.pos.z -= Math.sin(this.heading) * this.speed * dt;

    this.pitch += (-accelApplied * 0.004 - this.pitch) * Math.min(1, dt * 8);
    this.roll += (angularVel * this.speed * 0.008 - this.roll) * Math.min(1, dt * 8);
    this.syncMesh();
  }

  syncMesh() {
    if (!this.mesh) return;
    this.mesh.position.set(this.pos.x, 0, this.pos.z);
    // YXZ order keeps pitch and roll in the car's own frame.
    this.mesh.rotation.order = 'YXZ';
    this.mesh.rotation.set(this.pitch, this.heading - Math.PI / 2, this.roll);
    for (const wheel of this.frontWheels) wheel.rotation.y = this.steerAngle;
  }

  get kmh() { return Math.abs(this.speed) * 3.6; }
}
