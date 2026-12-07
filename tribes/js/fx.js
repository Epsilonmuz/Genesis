// Particles and flashes: camp fires and smoke, rain, lightning, sparkles for blessings and milestones.
import * as THREE from 'three';

const softDot = `void main(){ float d = length(gl_PointCoord - 0.5); if (d > 0.5) discard; gl_FragColor = vec4(vColor, vAlpha * smoothstep(0.5, 0.0, d)); }`;

class Puffs {
  // a pool of soft round particles; each has position, velocity, life, size and colour
  constructor(scene, max, additive) {
    this.max = max; this.n = 0;
    this.p = new Float32Array(max * 3); this.v = new Float32Array(max * 3); this.life = new Float32Array(max); this.age = new Float32Array(max);
    this.size0 = new Float32Array(max); this.size1 = new Float32Array(max); this.c0 = new Float32Array(max * 3); this.c1 = new Float32Array(max * 3);
    this.g = new THREE.BufferGeometry();
    this.aPos = new THREE.BufferAttribute(new Float32Array(max * 3), 3).setUsage(THREE.DynamicDrawUsage);
    this.aCol = new THREE.BufferAttribute(new Float32Array(max * 3), 3).setUsage(THREE.DynamicDrawUsage);
    this.aSize = new THREE.BufferAttribute(new Float32Array(max), 1).setUsage(THREE.DynamicDrawUsage);
    this.aAlpha = new THREE.BufferAttribute(new Float32Array(max), 1).setUsage(THREE.DynamicDrawUsage);
    this.g.setAttribute('position', this.aPos); this.g.setAttribute('color', this.aCol); this.g.setAttribute('size', this.aSize); this.g.setAttribute('alpha', this.aAlpha);
    const mat = new THREE.ShaderMaterial({
      transparent: true, depthWrite: false, blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending,
      uniforms: { scale: { value: 400 } },
      vertexShader: `attribute float size; attribute float alpha; attribute vec3 color; uniform float scale; varying vec3 vColor; varying float vAlpha;
        void main(){ vColor = color; vAlpha = alpha; vec4 mv = modelViewMatrix * vec4(position, 1.0); gl_Position = projectionMatrix * mv; gl_PointSize = size * scale / -mv.z; }`,
      fragmentShader: 'varying vec3 vColor; varying float vAlpha;\n' + softDot,
    });
    this.mat = mat;
    this.points = new THREE.Points(this.g, mat);
    this.points.frustumCulled = false;
    scene.add(this.points);
  }
  emit(x, y, z, vx, vy, vz, life, s0, s1, c0, c1) {
    if (this.n >= this.max) return;
    const i = this.n++;
    this.p.set([x, y, z], i * 3); this.v.set([vx, vy, vz], i * 3); this.life[i] = life; this.age[i] = 0;
    this.size0[i] = s0; this.size1[i] = s1; this.c0.set(c0, i * 3); this.c1.set(c1, i * 3);
  }
  update(dt, gravity = 0) {
    let w = 0;
    for (let i = 0; i < this.n; i++) {
      this.age[i] += dt;
      if (this.age[i] >= this.life[i]) continue;
      if (w !== i) {
        for (const arr of [this.p, this.v, this.c0, this.c1]) { arr[w * 3] = arr[i * 3]; arr[w * 3 + 1] = arr[i * 3 + 1]; arr[w * 3 + 2] = arr[i * 3 + 2]; }
        this.life[w] = this.life[i]; this.age[w] = this.age[i]; this.size0[w] = this.size0[i]; this.size1[w] = this.size1[i];
      }
      this.v[w * 3 + 1] += gravity * dt;
      this.p[w * 3] += this.v[w * 3] * dt; this.p[w * 3 + 1] += this.v[w * 3 + 1] * dt; this.p[w * 3 + 2] += this.v[w * 3 + 2] * dt;
      w++;
    }
    this.n = w;
    const P = this.aPos.array, C = this.aCol.array, S = this.aSize.array, A = this.aAlpha.array;
    for (let i = 0; i < this.n; i++) {
      const t = this.age[i] / this.life[i];
      P[i * 3] = this.p[i * 3]; P[i * 3 + 1] = this.p[i * 3 + 1]; P[i * 3 + 2] = this.p[i * 3 + 2];
      for (let c = 0; c < 3; c++) C[i * 3 + c] = this.c0[i * 3 + c] + (this.c1[i * 3 + c] - this.c0[i * 3 + c]) * t;
      S[i] = this.size0[i] + (this.size1[i] - this.size0[i]) * t;
      A[i] = Math.sin(Math.PI * Math.min(1, t * 1.3)) * (1 - t * 0.3);
    }
    this.g.setDrawRange(0, this.n);
    this.aPos.needsUpdate = this.aCol.needsUpdate = this.aSize.needsUpdate = this.aAlpha.needsUpdate = true;
  }
}

export class Effects {
  constructor(scene, renderer) {
    this.scene = scene;
    this.fire = new Puffs(scene, 900, true);
    this.smoke = new Puffs(scene, 700, false);
    this.spark = new Puffs(scene, 600, true);
    this.fireT = 0;
    // rain: falling streaks around the camera's target
    const n = 2200, pos = new Float32Array(n * 6);
    this.rainSeed = new Float32Array(n * 3);
    for (let i = 0; i < n; i++) this.rainSeed.set([Math.random() * 70 - 35, Math.random() * 30, Math.random() * 70 - 35], i * 3);
    this.rainGeo = new THREE.BufferGeometry();
    this.rainGeo.setAttribute('position', new THREE.BufferAttribute(pos, 3).setUsage(THREE.DynamicDrawUsage));
    this.rain = new THREE.LineSegments(this.rainGeo, new THREE.LineBasicMaterial({ color: 0xbfd6ff, transparent: true, opacity: 0.38, depthWrite: false }));
    this.rain.frustumCulled = false;
    this.rain.visible = false;
    scene.add(this.rain);
    this.bolts = [];
    this.boltMat = new THREE.MeshBasicMaterial({ color: 0xe8f0ff, transparent: true, opacity: 1, blending: THREE.AdditiveBlending, fog: false });
  }

  setScale(px) { for (const p of [this.fire, this.smoke, this.spark]) p.mat.uniforms.scale.value = px * 1.3; }

  update(dt, sim, target, time, speed) {
    // camp fires once a tribe knows fire, and the forge's smoke
    this.fireT += dt;
    if (this.fireT > 0.04) {
      this.fireT = 0;
      for (const t of sim.tribes) {
        const y = sim.heightAt(t.cx, t.cz);
        if (t.tech.has('fire')) {
          for (let k = 0; k < 3; k++) this.fire.emit(t.cx + (Math.random() - 0.5) * 0.4, y + 0.15, t.cz + (Math.random() - 0.5) * 0.4,
            (Math.random() - 0.5) * 0.3, 1.2 + Math.random() * 0.9, (Math.random() - 0.5) * 0.3, 0.5 + Math.random() * 0.35, 0.45, 0.08, [1.0, 0.75, 0.3], [0.9, 0.18, 0.05]);
          if (Math.random() < 0.35) this.smoke.emit(t.cx, y + 0.9, t.cz, 0.15 + Math.random() * 0.1, 0.7 + Math.random() * 0.3, (Math.random() - 0.5) * 0.2, 4 + Math.random() * 2, 0.4, 2.2, [0.45, 0.44, 0.44], [0.75, 0.76, 0.8]);
        }
      }
    }
    this.fire.update(dt, 0.4);
    this.smoke.update(dt, 0.05);
    this.spark.update(dt, -1.5);
    // rain
    const raining = sim.time < sim.rainUntil;
    this.rain.visible = raining;
    if (raining) {
      const P = this.rainGeo.attributes.position.array, S = this.rainSeed, n = S.length / 3;
      for (let i = 0; i < n; i++) {
        let y = (S[i * 3 + 1] - time * 26) % 30; if (y < 0) y += 30;
        const x = target.x + S[i * 3] + y * 0.12, z = target.z + S[i * 3 + 2];
        P.set([x, y, z, x - 0.06, y + 0.7, z], i * 6);
      }
      this.rainGeo.attributes.position.needsUpdate = true;
    }
    for (let i = this.bolts.length - 1; i >= 0; i--) {
      const b = this.bolts[i]; b.t -= dt;
      b.g.children.forEach((c) => (c.material.opacity = Math.max(0, b.t / 0.35)));
      if (b.t <= 0) { this.scene.remove(b.g); this.bolts.splice(i, 1); }
    }
  }

  sparkle(x, y, z, col, count = 36) {
    for (let i = 0; i < count; i++) {
      const a = Math.random() * 6.283, s = 1 + Math.random() * 2.2;
      this.spark.emit(x, y + 1.2, z, Math.cos(a) * s * 0.5, 2 + Math.random() * 2.5, Math.sin(a) * s * 0.5, 1 + Math.random() * 0.6, 0.35, 0.05, col, [1, 1, 1]);
    }
  }

  lightning(x, y, z) {
    const g = new THREE.Group();
    let cx = x + (Math.random() - 0.5) * 8, cy = 45, cz = z + (Math.random() - 0.5) * 8;
    const mat = this.boltMat.clone();
    for (let i = 0; i < 12; i++) {
      const f = 1 / (12 - i);
      const nx = cx + (x - cx) * f + (i < 11 ? (Math.random() - 0.5) * 2.4 : 0);
      const ny = cy + (y - cy) * f, nz = cz + (z - cz) * f + (i < 11 ? (Math.random() - 0.5) * 2.4 : 0);
      const len = Math.hypot(nx - cx, ny - cy, nz - cz);
      const seg = new THREE.Mesh(new THREE.CylinderGeometry(0.12, 0.12, len, 5), mat);
      seg.position.set((cx + nx) / 2, (cy + ny) / 2, (cz + nz) / 2);
      seg.lookAt(nx, ny, nz); seg.rotateX(Math.PI / 2);
      g.add(seg);
      cx = nx; cy = ny; cz = nz;
    }
    this.scene.add(g);
    this.bolts.push({ g, t: 0.35 });
    for (let i = 0; i < 40; i++) {
      const a = Math.random() * 6.283;
      this.fire.emit(x, y + 0.3, z, Math.cos(a) * 3, 2 + Math.random() * 3, Math.sin(a) * 3, 0.8, 0.6, 0.1, [1, 0.8, 0.4], [0.8, 0.2, 0.05]);
    }
  }
}
