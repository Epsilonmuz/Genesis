// Hand-made low-poly art in one style: soft rounded trees, chunky rocks, thatched huts and small buildings.
// Everything is built from simple shapes with colours baked into the vertices, so it renders fast on a phone.
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

// ---------------------------------------------------------------- helpers
const hash = (x, y, z) => { const s = Math.sin(x * 127.1 + y * 311.7 + z * 74.7) * 43758.5453; return s - Math.floor(s); };
export function vnoise(x, y, z) {
  const xi = Math.floor(x), yi = Math.floor(y), zi = Math.floor(z), xf = x - xi, yf = y - yi, zf = z - zi;
  const u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf), w = zf * zf * (3 - 2 * zf);
  const l = (a, b, t) => a + (b - a) * t;
  const c = (i, j, k) => hash(xi + i, yi + j, zi + k);
  return l(l(l(c(0, 0, 0), c(1, 0, 0), u), l(c(0, 1, 0), c(1, 1, 0), u), v), l(l(c(0, 0, 1), c(1, 0, 1), u), l(c(0, 1, 1), c(1, 1, 1), u), v), w);
}

// a part: plain geometry with a colour function, ready to merge
function part(geo, colorFn, { flat = false, displace = 0, seed = 0, freq = 2.2 } = {}) {
  let g = geo.index ? geo.toNonIndexed() : geo;
  g.deleteAttribute('uv');
  const pos = g.attributes.position, nor = g.attributes.normal, col = new Float32Array(pos.count * 3);
  const c = new THREE.Color();
  if (displace) {
    // push points along their normal by a little noise, matching shared corners so there are no cracks
    for (let i = 0; i < pos.count; i++) {
      const x = pos.getX(i), y = pos.getY(i), z = pos.getZ(i);
      const n = (vnoise(x * freq + seed, y * freq, z * freq) - 0.5) * 2 * displace;
      pos.setXYZ(i, x + nor.getX(i) * n, y + nor.getY(i) * n, z + nor.getZ(i) * n);
    }
  }
  if (flat) g.computeVertexNormals();
  for (let i = 0; i < pos.count; i++) {
    colorFn(c, pos.getX(i), pos.getY(i), pos.getZ(i), nor.getY(i), i);
    col[i * 3] = c.r; col[i * 3 + 1] = c.g; col[i * 3 + 2] = c.b;
  }
  g.setAttribute('color', new THREE.BufferAttribute(col, 3));
  return g;
}
const solid = (hex, vary = 0.04) => { const base = new THREE.Color(hex); return (c, x, y, z) => { c.copy(base).offsetHSL(0, 0, (hash(x * 3, y * 3, z * 3) - 0.5) * vary); }; };
const gradient = (lo, hi, y0, y1, vary = 0.05) => {
  const a = new THREE.Color(lo), b = new THREE.Color(hi);
  return (c, x, y, z) => { const t = Math.min(1, Math.max(0, (y - y0) / (y1 - y0))); c.copy(a).lerp(b, t * t * (3 - 2 * t)).offsetHSL((hash(x, y, z) - 0.5) * 0.015, 0, (hash(x * 2, y * 5, z * 2) - 0.5) * vary); };
};
const at = (g, x, y, z, rx = 0, ry = 0, rz = 0, sx = 1, sy = sx, sz = sx) => {
  const m = new THREE.Matrix4().compose(new THREE.Vector3(x, y, z), new THREE.Quaternion().setFromEuler(new THREE.Euler(rx, ry, rz)), new THREE.Vector3(sx, sy, sz));
  g.applyMatrix4(m); return g;
};
const merge = (parts) => { const g = mergeGeometries(parts, false); g.computeBoundingSphere(); return g; };

// ---------------------------------------------------------------- trees
const LEAF = [
  ['#2f6b34', '#9bd45a'], // fresh green
  ['#2c5e3a', '#7fc06a'], // deep green
  ['#4c6a2a', '#c9d65a'], // yellow-green
  ['#7a3d22', '#f2a64a'], // autumn
];
export function broadleaf(v = 0) {
  const [lo, hi] = LEAF[v % LEAF.length];
  const parts = [part(at(new THREE.CylinderGeometry(0.07, 0.13, 1.1, 7), 0, 0.55, 0), gradient('#4a3220', '#7a5636', 0, 1.1))];
  parts.push(part(at(new THREE.CylinderGeometry(0.03, 0.05, 0.5, 5), 0.16, 1.0, 0, 0, 0, -0.8), solid('#5c4029')));
  const blobs = [[0, 1.55, 0, 0.62], [0.36, 1.32, 0.12, 0.42], [-0.3, 1.38, -0.18, 0.46], [0.08, 1.95, -0.06, 0.4], [-0.12, 1.25, 0.34, 0.38]];
  blobs.forEach(([x, y, z, r], k) => {
    parts.push(part(at(new THREE.IcosahedronGeometry(r, 2), x, y, z), gradient(lo, hi, 0.85, 2.3, 0.07), { displace: r * 0.16, seed: v * 7 + k, freq: 4 }));
  });
  return merge(parts);
}
export function pine(v = 0) {
  const lo = v % 2 ? '#1d4a3a' : '#24503a', hi = v % 2 ? '#5fa070' : '#6db36a';
  const parts = [part(at(new THREE.CylinderGeometry(0.06, 0.11, 0.8, 6), 0, 0.4, 0), solid('#5a3c26'))];
  [[0.62, 0.95, 0.6], [0.5, 0.85, 1.15], [0.36, 0.75, 1.62], [0.2, 0.55, 2.0]].forEach(([r, h, y], k) => {
    parts.push(part(at(new THREE.ConeGeometry(r, h, 9, 2), 0, y, 0, 0, k * 0.4, 0), gradient(lo, hi, y - h / 2, y + h / 2 + 0.3, 0.06), { displace: 0.05, seed: k + v * 3, freq: 5 }));
  });
  return merge(parts);
}
export function palm() {
  const parts = [];
  for (let i = 0; i < 6; i++) parts.push(part(at(new THREE.CylinderGeometry(0.07, 0.09, 0.34, 6), Math.sin(i * 0.3) * 0.1 * i, 0.17 + i * 0.31, 0, 0, 0, -0.06 * i), solid(i % 2 ? '#8a6a44' : '#a07c50')));
  for (let k = 0; k < 7; k++) {
    const a = k * 0.9, leaf = new THREE.ConeGeometry(0.16, 1.2, 4, 1);
    at(leaf, 0, 0.6, 0); leaf.scale(1, 1, 0.25);
    const m = new THREE.Matrix4().makeRotationZ(1.3 - (k % 2) * 0.3); leaf.applyMatrix4(m);
    leaf.applyMatrix4(new THREE.Matrix4().makeRotationY(a)); leaf.translate(0.5, 1.95, 0);
    parts.push(part(leaf, gradient('#3f7a2c', '#a6d75a', 1.5, 2.2)));
  }
  return merge(parts);
}
export function stump() {
  return merge([part(at(new THREE.CylinderGeometry(0.13, 0.17, 0.26, 8), 0, 0.13, 0), (c, x, y) => c.set(y > 0.25 ? '#d8b07a' : '#6a4a30'))]);
}

// ---------------------------------------------------------------- rocks, bushes, ore, grass
export function rock(v = 0) {
  return merge([part(at(new THREE.IcosahedronGeometry(0.5, 1), 0, 0.22, 0, 0, v, 0, 1, 0.72, 0.9), (c, x, y, z, ny) => {
    c.set(v % 2 ? '#a39b90' : '#8f8a86').lerp(new THREE.Color('#6f9a4a'), ny > 0.75 && y > 0.4 ? 0.55 : 0).offsetHSL(0, 0, (hash(x, y, z) - 0.5) * 0.08);
  }, { flat: true, displace: 0.14, seed: v * 5 + 1, freq: 2.5 })]);
}
export function bush() {
  const parts = [];
  [[0, 0.32, 0, 0.36], [0.26, 0.24, 0.08, 0.26], [-0.22, 0.26, -0.1, 0.28]].forEach(([x, y, z, r], k) =>
    parts.push(part(at(new THREE.IcosahedronGeometry(r, 1), x, y, z), gradient('#2a5a2c', '#78b850', 0, 0.7), { displace: 0.05, seed: k })));
  return merge(parts);
}
export function berry() { return merge([part(new THREE.IcosahedronGeometry(0.075, 1), (c, x, y) => c.set(y > 0.03 ? '#ff5a6e' : '#c41a3a'))]); }
export function crystal() {
  const parts = [];
  [[0, 0, 0, 0.2, 0.7, 0.1], [0.18, 0, 0.05, 0.13, 0.45, -0.4], [-0.14, 0, 0.1, 0.12, 0.4, 0.5], [0.02, 0, -0.17, 0.11, 0.35, 0.3]].forEach(([x, y, z, r, h, t]) =>
    parts.push(part(at(new THREE.OctahedronGeometry(1, 0), x, h * 0.45, z, t, 0, t * 0.6, r, h, r), gradient('#5a2ea8', '#d6a8ff', 0, 0.7), { flat: true })));
  parts.push(part(at(new THREE.IcosahedronGeometry(0.28, 0), 0, 0.05, 0, 0, 0, 0, 1, 0.45, 1), solid('#7d7670'), { flat: true }));
  return merge(parts);
}
// a tuft of grass blades, darker at the root
export function grassTuft() {
  const pos = [], col = [], lo = 0.42, hi = 1.18;
  for (let b = 0; b < 5; b++) {
    const a = b * 1.26 + 0.3, r = 0.05 + (b % 2) * 0.05, x = Math.cos(a) * r, z = Math.sin(a) * r, h = 0.26 + (b % 3) * 0.08, w = 0.035;
    const lean = 0.08 + 0.05 * (b % 2), tx = x + Math.cos(a) * lean, tz = z + Math.sin(a) * lean;
    const px = -Math.sin(a) * w, pz = Math.cos(a) * w;
    pos.push(x - px, 0, z - pz, x + px, 0, z + pz, tx, h, tz);
    col.push(lo, lo, lo, lo, lo, lo, hi, hi, hi);
  }
  const g = new THREE.BufferGeometry();
  g.setAttribute('position', new THREE.Float32BufferAttribute(pos, 3));
  g.setAttribute('color', new THREE.Float32BufferAttribute(col, 3));
  g.setAttribute('normal', new THREE.Float32BufferAttribute(pos.map((_, i) => (i % 3 === 1 ? 1 : 0)), 3));
  return g;
}
export function flower(hex) {
  return merge([
    part(at(new THREE.CylinderGeometry(0.008, 0.008, 0.22, 3), 0, 0.11, 0), solid('#4f8a34')),
    part(at(new THREE.IcosahedronGeometry(0.045, 0), 0, 0.23, 0, 0, 0, 0, 1, 0.55, 1), solid(hex, 0.1)),
  ]);
}
export function cloud(v = 0) {
  const parts = [];
  const n = 5 + (v % 3);
  for (let k = 0; k < n; k++) {
    const x = (k - n / 2) * 1.1 + Math.sin(k * 2.1 + v) * 0.4, r = 1.0 + 0.6 * Math.sin(k * 1.7 + v * 1.3) ** 2 + (k > 0 && k < n - 1 ? 0.4 : 0);
    parts.push(part(at(new THREE.IcosahedronGeometry(r, 2), x, r * 0.35, Math.cos(k * 1.3 + v) * 0.6, 0, 0, 0, 1, 0.8, 1), (c, px, py) => c.setRGB(1, 1, 1).lerp(new THREE.Color('#b9c7dc'), Math.max(0, Math.min(1, 0.6 - py * 0.45)))));
  }
  return merge(parts);
}

// ---------------------------------------------------------------- the camp and its buildings
export const MAT = {};
function mats() {
  if (MAT.v) return MAT;
  MAT.v = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.88, metalness: 0 });
  MAT.glow = new THREE.MeshStandardMaterial({ color: 0xffa040, emissive: 0xff7a20, emissiveIntensity: 2.2, roughness: 0.6 });
  return MAT;
}
const mesh = (g, m) => { const o = new THREE.Mesh(g, m || mats().v); o.castShadow = true; o.receiveShadow = true; return o; };

function thatchRoof(r, h, y, hex = '#d9b56a') {
  const base = new THREE.Color(hex);
  return part(at(new THREE.ConeGeometry(r, h, 12, 4), 0, y, 0), (c, x, py, z) => {
    const band = Math.floor((py - y + h / 2) / h * 4);
    c.copy(base).offsetHSL(0, 0, (band % 2 ? -0.05 : 0.03) + (hash(x * 5, py, z * 5) - 0.5) * 0.06);
  }, { displace: 0.04, freq: 6 });
}
export function hut(tribeHex, v = 0) {
  mats();
  const parts = [
    part(at(new THREE.CylinderGeometry(0.95, 1.02, 1.05, 14, 2), 0, 0.52, 0), (c, x, y, z) => c.set(v % 2 ? '#c99a6a' : '#b98a5e').offsetHSL(0, 0, (hash(Math.atan2(z, x) * 7, y * 4, 1) - 0.5) * 0.1)),
    thatchRoof(1.35, 1.25, 1.62, v % 2 ? '#e0bd70' : '#d4ad62'),
    part(at(new THREE.CylinderGeometry(1.1, 1.18, 0.12, 14), 0, 1.06, 0), solid(tribeHex, 0.02)),
    part(at(new THREE.BoxGeometry(0.42, 0.72, 0.1), 0, 0.36, 0.98), solid('#3a2818')),
    part(at(new THREE.CylinderGeometry(0.04, 0.04, 0.5, 5), 0, 2.4, 0), solid('#6a4a30')),
  ];
  return mesh(merge(parts));
}
export function tent(tribeHex) {
  mats();
  const parts = [part(at(new THREE.ConeGeometry(0.9, 1.6, 9, 16, true), 0, 0.8, 0), (c, x, y, z) => c.set('#d6b88e').lerp(new THREE.Color(tribeHex), y > 1.05 && y < 1.25 ? 0.85 : 0).lerp(new THREE.Color('#a8865e'), y < 0.15 ? 0.6 : 0).offsetHSL(0, 0, (hash(x * 4, y * 4, z * 4) - 0.5) * 0.06), { displace: 0.03, freq: 4 })];
  for (let k = 0; k < 4; k++) parts.push(part(at(new THREE.CylinderGeometry(0.025, 0.025, 0.5, 4), Math.cos(k * 1.6) * 0.08, 1.75, Math.sin(k * 1.6) * 0.08, Math.sin(k * 1.6) * 0.3, 0, -Math.cos(k * 1.6) * 0.3), solid('#6a4a30')));
  parts.push(part(at(new THREE.BoxGeometry(0.36, 0.6, 0.06), 0, 0.3, 0.72, -0.4, 0, 0), solid('#4a3420')));
  return mesh(merge(parts));
}
export function banner(tribeHex) {
  mats();
  const parts = [
    part(at(new THREE.CylinderGeometry(0.05, 0.06, 2.8, 6), 0, 1.4, 0), solid('#6a4a30')),
    part(at(new THREE.BoxGeometry(0.7, 0.9, 0.04), 0.38, 2.3, 0), solid(tribeHex, 0.03)),
    part(at(new THREE.ConeGeometry(0.1, 0.22, 6), 0, 2.9, 0), solid('#ffd58a')),
  ];
  return mesh(merge(parts));
}
export function firePit() {
  mats();
  const parts = [];
  for (let i = 0; i < 9; i++) parts.push(part(at(new THREE.IcosahedronGeometry(0.15, 0), Math.cos(i * 0.7) * 0.48, 0.07, Math.sin(i * 0.7) * 0.48, i, i, 0, 1, 0.7, 1), solid('#8a8580', 0.1), { flat: true }));
  for (let i = 0; i < 3; i++) parts.push(part(at(new THREE.CylinderGeometry(0.05, 0.06, 0.7, 6), 0, 0.12, 0, Math.PI / 2, i * 1.05, 0.25), solid('#4a3020')));
  return mesh(merge(parts));
}
export function logPile() {
  mats();
  const parts = [];
  for (let r = 0; r < 3; r++) for (let i = 0; i < 3 - r; i++) parts.push(part(at(new THREE.CylinderGeometry(0.12, 0.12, 1.0, 8), (i - (2 - r) / 2) * 0.25, 0.12 + r * 0.21, 0, Math.PI / 2, 0, 0), (c, x, y, z) => c.set(Math.abs(z) > 0.49 ? '#e0b880' : '#7a5232')));
  return mesh(merge(parts));
}
export function stonePile() {
  mats();
  const parts = [];
  [[0, 0, 0.3], [0.32, 0.05, 0.22], [-0.28, -0.1, 0.24], [0.05, 0.25, 0.2], [0.1, -0.3, 0.18]].forEach(([x, z, r], k) =>
    parts.push(part(at(new THREE.IcosahedronGeometry(r, 0), x, r * 0.7, z, k, k * 2, 0), solid(k % 2 ? '#9a948c' : '#b0aaa0', 0.06), { flat: true })));
  return mesh(merge(parts));
}
export function foodBasket() {
  mats();
  const parts = [part(at(new THREE.CylinderGeometry(0.42, 0.32, 0.4, 12, 2, true), 0, 0.2, 0), (c, x, y, z) => c.set('#b88a4a').offsetHSL(0, 0, (Math.floor(y * 12) % 2) * 0.05))];
  parts.push(part(at(new THREE.CylinderGeometry(0.32, 0.32, 0.04, 12), 0, 0.02, 0), solid('#8a6438')));
  for (let i = 0; i < 9; i++) parts.push(part(at(new THREE.IcosahedronGeometry(0.1, 1), Math.cos(i * 2.4) * 0.22 * (i % 3) / 2, 0.4, Math.sin(i * 2.4) * 0.22 * (i % 3) / 2), solid(['#e8384f', '#ffb03a', '#9bd45a'][i % 3], 0.05)));
  return mesh(merge(parts));
}

// buildings that appear with each discovery
export function building(id, tribeHex) {
  mats();
  const g = new THREE.Group();
  const add = (geo, m) => { const o = mesh(geo, m); g.add(o); return o; };
  if (id === 'farming') {
    // a field of crops in rows and a little windmill
    const rows = [part(at(new THREE.BoxGeometry(3.2, 0.1, 2.4), 0, 0.03, 0), solid('#7a5634', 0.05))];
    for (let r = 0; r < 5; r++) for (let k = 0; k < 7; k++)
      rows.push(part(at(new THREE.ConeGeometry(0.11, 0.42, 5), -1.35 + k * 0.45, 0.28, -0.9 + r * 0.45, 0, k, 0), gradient('#5f8a2a', '#f0d060', 0.1, 0.48)));
    add(merge(rows));
    const mill = new THREE.Group(); mill.position.set(2.5, 0, 0.3); g.add(mill);
    mill.add(mesh(merge([
      part(at(new THREE.CylinderGeometry(0.42, 0.6, 2.2, 10), 0, 1.1, 0), (c, x, y) => c.set('#e9dcc4').offsetHSL(0, 0, Math.floor(y * 4) % 2 ? -0.03 : 0.02)),
      part(at(new THREE.ConeGeometry(0.58, 0.8, 10), 0, 2.6, 0), solid(tribeHex, 0.03)),
      part(at(new THREE.BoxGeometry(0.3, 0.5, 0.06), 0, 0.25, 0.58), solid('#4a3420')),
    ])));
    const fan = new THREE.Group(); fan.position.set(0, 2.1, 0.5); mill.add(fan);
    for (let k = 0; k < 4; k++) { const b = mesh(merge([part(at(new THREE.BoxGeometry(0.16, 1.1, 0.03), 0, 0.62, 0), solid('#f4ecdc'))])); b.rotation.z = k * Math.PI / 2; fan.add(b); }
    g.userData.fan = fan;
  } else if (id === 'granary') {
    const parts = [part(at(new THREE.CylinderGeometry(0.8, 0.8, 1.0, 12), 0, 1.1, 0), solid('#c49a64', 0.06)), thatchRoof(1.15, 1.0, 2.05, '#e2c27a')];
    for (let k = 0; k < 4; k++) parts.push(part(at(new THREE.CylinderGeometry(0.07, 0.07, 0.6, 5), Math.cos(k * 1.57 + 0.78) * 0.55, 0.3, Math.sin(k * 1.57 + 0.78) * 0.55), solid('#6a4a30')));
    parts.push(part(at(new THREE.BoxGeometry(0.2, 0.7, 0.6), 0.85, 0.35, 0, 0, 0, 0.5), solid('#7a5634')));
    add(merge(parts));
  } else if (id === 'metal') {
    add(merge([
      part(at(new THREE.BoxGeometry(1.6, 0.9, 1.2), 0, 0.45, 0), solid('#9a948c', 0.08), { flat: true }),
      part(at(new THREE.BoxGeometry(0.5, 1.6, 0.5), 0.5, 1.4, -0.3), solid('#8a847e', 0.08)),
      part(at(new THREE.BoxGeometry(1.9, 0.12, 1.5), 0, 1.25, 0.15, 0.12, 0, 0), solid(tribeHex, 0.03)),
      part(at(new THREE.BoxGeometry(0.5, 0.3, 0.25), -0.3, 0.85, 0.75), solid('#3a3a40')),
    ]));
    const glow = add(new THREE.BoxGeometry(0.6, 0.35, 0.05), mats().glow); glow.position.set(0, 0.35, 0.61); glow.castShadow = false;
  } else if (id === 'tools') {
    add(merge([
      part(at(new THREE.BoxGeometry(1.4, 0.12, 0.6), 0, 0.7, 0), solid('#a07a50')),
      ...[[-0.6, -0.22], [0.6, -0.22], [-0.6, 0.22], [0.6, 0.22]].map(([x, z]) => part(at(new THREE.BoxGeometry(0.1, 0.7, 0.1), x, 0.35, z), solid('#6a4a30'))),
      part(at(new THREE.BoxGeometry(0.5, 0.06, 0.15), 0.2, 0.79, 0.05, 0, 0.4, 0), solid('#8a8a90')),
      part(at(new THREE.CylinderGeometry(0.03, 0.03, 0.6, 5), -0.35, 0.8, 0, 0, 0, Math.PI / 2), solid('#7a5232')),
    ]));
    const pile = logPile(); pile.position.set(0, 0, 1.0); pile.scale.setScalar(0.9); g.add(pile);
  } else if (id === 'baskets') {
    for (let k = 0; k < 3; k++) { const b = foodBasket(); b.position.set(k * 0.8 - 0.8, 0, (k % 2) * 0.4); g.add(b); }
  } else if (id === 'spears') {
    const parts = [part(at(new THREE.BoxGeometry(1.6, 0.08, 0.08), 0, 1.0, 0), solid('#6a4a30'))];
    for (const x of [-0.75, 0.75]) parts.push(part(at(new THREE.CylinderGeometry(0.05, 0.05, 1.1, 5), x, 0.55, 0), solid('#6a4a30')));
    for (let k = 0; k < 5; k++) {
      parts.push(part(at(new THREE.CylinderGeometry(0.025, 0.025, 1.7, 4), -0.6 + k * 0.3, 0.85, 0.18, -0.2, 0, 0), solid('#8a6a44')));
      parts.push(part(at(new THREE.ConeGeometry(0.05, 0.22, 4), -0.6 + k * 0.3, 1.78, 0.36, -0.2, 0, 0), solid('#b0b4bc')));
    }
    add(merge(parts));
  } else if (id === 'well') {
    add(merge([
      part(at(new THREE.CylinderGeometry(0.55, 0.6, 0.6, 12, 1, true), 0, 0.3, 0), solid('#a8a29a', 0.1), { flat: true }),
      part(at(new THREE.CylinderGeometry(0.5, 0.5, 0.05, 12), 0, 0.4, 0), solid('#2a6a8a')),
      ...[-0.5, 0.5].map((x) => part(at(new THREE.CylinderGeometry(0.04, 0.04, 1.2, 5), x, 0.9, 0), solid('#6a4a30'))),
      part(at(new THREE.ConeGeometry(0.85, 0.5, 4), 0, 1.65, 0, 0, Math.PI / 4, 0), solid(tribeHex, 0.03)),
    ]));
  }
  return g;
}
