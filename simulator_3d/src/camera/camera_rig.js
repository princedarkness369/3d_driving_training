// Spring-damped chase camera and first-person cockpit camera (specification 6.3).
import * as THREE from 'three';

export class CameraRig {
  constructor(car) {
    this.car = car;
    this.camera = new THREE.PerspectiveCamera(62, 1, 0.3, 1200);
    this.mirrorCamera = new THREE.PerspectiveCamera(30, 3.5, 0.5, 600);
    this.mode = 'CHASE';
    this.target = new THREE.Vector3();
    this.snap = true;
  }

  setMode(mode) {
    this.mode = mode === 'COCKPIT' ? 'COCKPIT' : 'CHASE';
    this.car.userData.setCockpit(this.mode === 'COCKPIT');
    this.camera.fov = this.mode === 'COCKPIT' ? 72 : 62;
    this.camera.updateProjectionMatrix();
    this.snap = true;
  }

  toggle() { this.setMode(this.mode === 'CHASE' ? 'COCKPIT' : 'CHASE'); }

  resize(width, height) {
    this.camera.aspect = width / height;
    this.camera.updateProjectionMatrix();
  }

  update(dt, heading, steerAngle, kmh) {
    const forward = new THREE.Vector3(Math.cos(heading), 0, -Math.sin(heading));
    this.car.updateMatrixWorld();
    if (this.mode === 'COCKPIT') {
      this.camera.position.copy(this.car.localToWorld(new THREE.Vector3(-0.35, 1.18, 0.1)));
      this.target.copy(this.car.localToWorld(new THREE.Vector3(-0.35, 1.02, -8)));
    } else {
      const desired = this.car.position.clone().addScaledVector(forward, -6.5);
      desired.y = 2.6;
      const look = this.car.position.clone().addScaledVector(forward, 4);
      look.y = 1;
      const blend = this.snap ? 1 : 1 - Math.exp(-6 * dt);
      this.camera.position.lerp(desired, blend);
      this.target.lerp(look, blend);
    }
    this.snap = false;
    this.camera.lookAt(this.target);
    this.car.userData.updateInterior(steerAngle, kmh);

    this.mirrorCamera.position.copy(this.car.localToWorld(new THREE.Vector3(0, 1.5, 0.9)));
    this.mirrorCamera.lookAt(this.car.localToWorld(new THREE.Vector3(0, 1.2, 12)));
  }

  render(renderer, scene) {
    const size = renderer.getSize(new THREE.Vector2());
    renderer.setViewport(0, 0, size.x, size.y);
    renderer.render(scene, this.camera);
    if (this.mode !== 'COCKPIT') return;
    // Rear-view mirror, drawn as a small inset at the top centre.
    const width = Math.min(280, size.x * 0.3);
    const height = width / 3.5;
    const x = (size.x - width) / 2;
    const y = size.y - height - 10;
    renderer.setScissorTest(true);
    renderer.setScissor(x, y, width, height);
    renderer.setViewport(x, y, width, height);
    renderer.render(scene, this.mirrorCamera);
    renderer.setScissorTest(false);
  }
}
