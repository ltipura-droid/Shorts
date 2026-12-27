// Vorschau der Maps mit three.js. Zeigt Aufbau, Farben und die eigenen Texturen, ist aber kein Roblox-Bild.
import * as T from 'three';
import { EffectComposer } from 'three/examples/jsm/postprocessing/EffectComposer.js';
import { RenderPass } from 'three/examples/jsm/postprocessing/RenderPass.js';
import { GTAOPass } from 'three/examples/jsm/postprocessing/GTAOPass.js';
import { UnrealBloomPass } from 'three/examples/jsm/postprocessing/UnrealBloomPass.js';
import { GLTFLoader } from 'three/examples/jsm/loaders/GLTFLoader.js';
import { OutputPass } from 'three/examples/jsm/postprocessing/OutputPass.js';
import { RoomEnvironment } from 'three/examples/jsm/environments/RoomEnvironment.js';

const MAP = { Concrete: 'Beton', Limestone: 'Beton', Plaster: 'Beton', Pavement: 'Beton', Cobblestone: 'Beton', Sandstone: 'Beton', Brick: 'Beton',
  CorrodedMetal: 'Lackmetall', Metal: 'Metall', DiamondPlate: 'Metall', Asphalt: 'Asphalt', Fabric: 'Stoff' };

window.draw = async ({ people = [], kids, room, gun, waffen, team, tex, pos, look, fov, W, H }) => {
  const air = gun || fov ? 0.0038 : 0.0008;
  const scene = new T.Scene(), haze = new T.Color(0.62, 0.63, 0.61);
  const sky = Object.assign(document.createElement('canvas'), { width: 1024, height: 512 }), sx = sky.getContext('2d');
  const grad = sx.createLinearGradient(0, 0, 0, 512); grad.addColorStop(0, '#6f7a86'); grad.addColorStop(0.42, '#a9adae'); grad.addColorStop(0.5, '#c9c8c2');
  sx.fillStyle = grad; sx.fillRect(0, 0, 1024, 512);
  for (let i = 0; i < 420; i++) { // Wolken, in Roblox kommen sie vom Clouds-Objekt
    const x = (i * 397.3) % 1024, y = 40 + (i * i * 7.7) % 190, r = 14 + (i * 13) % 46, c = sx.createRadialGradient(x, y, 0, x, y, r);
    const v = i % 3 ? '232,232,230' : '120,126,132'; c.addColorStop(0, `rgba(${v},0.13)`); c.addColorStop(1, `rgba(${v},0)`); sx.fillStyle = c; sx.fillRect(x - r, y - r, 2 * r, 2 * r);
  }
  const st = new T.CanvasTexture(sky); st.colorSpace = T.SRGBColorSpace; st.mapping = T.EquirectangularReflectionMapping;
  scene.background = st; scene.backgroundRotation.y = 2.4; scene.fog = new T.FogExp2(haze, air);
  const renderer = new T.WebGLRenderer({ antialias: true });
  renderer.setSize(W, H); renderer.shadowMap.enabled = true; renderer.shadowMap.type = T.PCFSoftShadowMap;
  renderer.toneMapping = T.ACESFilmicToneMapping; renderer.toneMappingExposure = 0.95;
  document.body.append(renderer.domElement);
  scene.environment = new T.PMREMGenerator(renderer).fromScene(new RoomEnvironment()).texture;
  scene.environmentIntensity = 0.35;
  const cam = new T.PerspectiveCamera(fov || (gun ? 75 : 50), W / H, 0.1, 900);
  cam.position.set(...pos); cam.lookAt(...look); cam.updateMatrixWorld(); scene.add(cam);
  scene.add(new T.HemisphereLight(0xcfd6dc, 0x6b655a, 0.9));
  const sun = new T.DirectionalLight(0xfff0d8, 3.2);
  sun.position.set(150, 130, -90); sun.castShadow = true; sun.shadow.mapSize.set(8192, 8192); sun.shadow.bias = -0.0004; sun.shadow.normalBias = 0.08; sun.shadow.radius = 3;
  Object.assign(sun.shadow.camera, { left: -190, right: 190, top: 190, bottom: -190, far: 600 }); scene.add(sun);

  if (room) { // Halle hinter dem Hauptmenue: kaum Tageslicht, Strahler aus Showroom.luau
    scene.fog = null; scene.background = new T.Color(0x2a2d2e); scene.children.filter(x => x.isHemisphereLight).forEach(x => x.intensity = 0.35); sun.intensity = 0.5; scene.environmentIntensity = 0.28;
    for (const l of room) {
      if (!l[10]) { const q = new T.PointLight(new T.Color().setRGB(l[6], l[7], l[8], T.SRGBColorSpace), l[9] * 45, 34, 1.6); q.position.set(l[0], l[1] - 0.4, l[2]); scene.add(q); continue; }
      const s = new T.SpotLight(new T.Color().setRGB(l[6], l[7], l[8], T.SRGBColorSpace), l[9] * 95, 40, l[10] / 2 * Math.PI / 180, 0.6, 1.7);
      s.position.set(l[0], l[1], l[2]); s.target.position.set(l[0] + l[3], l[1] + l[4], l[2] + l[5]); s.castShadow = l[9] >= 3.2; s.shadow.mapSize.set(2048, 2048); s.shadow.bias = -0.0005; s.shadow.normalBias = 0.03; scene.add(s, s.target);
    }
  }
  const loaded = {};
  for (const [k, url] of Object.entries(tex)) {
    const t = await new T.TextureLoader().loadAsync(url);
    t.wrapS = t.wrapT = T.RepeatWrapping; t.anisotropy = 8; if (k.endsWith('color')) t.colorSpace = T.SRGBColorSpace; loaded[k] = t;
  }
  const cache = {};
  const material = (name, col, glassy) => {
    const key = name + col + glassy; if (cache[key]) return cache[key];
    const color = new T.Color().setRGB(...col, T.SRGBColorSpace);
    if (name === 'Neon') return cache[key] = new T.MeshBasicMaterial({ color: color.clone().multiplyScalar(2.2) });
    if (typeof glassy === 'number') return cache[key] = new T.MeshStandardMaterial({ color, transparent: true, opacity: 1 - glassy, roughness: 0.9, depthWrite: false });
    if (glassy) return cache[key] = new T.MeshStandardMaterial({ color, transparent: true, opacity: 0.45, roughness: 0.05 });
    const t = MAP[name];
    return cache[key] = t ? new T.MeshStandardMaterial({ color, map: loaded[t + '_color'], normalMap: loaded[t + '_normal'], roughnessMap: loaded[t + '_roughness'], metalnessMap: loaded[t + '_metalness'], metalness: 1 })
      : new T.MeshStandardMaterial({ color, roughness: name === 'Glass' ? 0.1 : 0.75, metalness: name === 'Glass' ? 0.4 : 0 });
  };
  const uv = (g, w, h, d, tile, m) => { // Weltgrosse Kacheln je Seite
    const p = g.attributes.position, n = g.attributes.normal, u = g.attributes.uv, shift = (m.elements[12] * 7 + m.elements[14] * 13) % 1;
    for (let i = 0; i < p.count; i++) {
      const ax = Math.abs(n.getX(i)), ay = Math.abs(n.getY(i)), az = Math.abs(n.getZ(i));
      const [a, b] = ay >= ax && ay >= az ? [p.getX(i), p.getZ(i)] : ax > az ? [p.getZ(i), p.getY(i)] : [p.getX(i), p.getY(i)];
      u.setXY(i, a / tile + shift, b / tile + shift);
    }
  };
  const shape = (wedge, cyl, [w, h, d]) => {
    if (cyl === 'Ball') return new T.SphereGeometry(Math.min(w, h, d) / 2, 24, 16);
    if (cyl === 'Cylinder') { const r = Math.min(h, d) / 2; return new T.CylinderGeometry(r, r, w, 28).rotateZ(Math.PI / 2); }
    if (!wedge) return new T.BoxGeometry(w, h, d);
    const g = new T.ExtrudeGeometry(new T.Shape([new T.Vector2(-d / 2, -h / 2), new T.Vector2(d / 2, -h / 2), new T.Vector2(d / 2, h / 2)]), { depth: w, bevelEnabled: false });
    return g.translate(0, 0, -w / 2).rotateY(-Math.PI / 2);
  };
  const nets = {}; // Netze aus Waffen.glb, auf ihre Mitte bezogen wie in Roblox
  if (waffen) {
    const g = await new GLTFLoader().parseAsync(Uint8Array.from(atob(waffen), c => c.charCodeAt(0)).buffer, '');
    g.scene.traverse(o => { if (!o.isMesh) return; o.geometry.computeBoundingBox(); const b = o.geometry.boundingBox, c = b.getCenter(new T.Vector3()), s = b.getSize(new T.Vector3());
      if (o.material.map) o.material.map.anisotropy = 8; nets[o.name] = { mat: o.material, geo: o.geometry.clone().translate(-c.x, -c.y, -c.z), size: s }; });
  }
  const net = (p, parent, m, shadow) => {
    const n = nets[p.shape.slice(5)], f = i => p.size[i] / Math.max(n.size.getComponent(i), 1e-6), cloth = team === 'Blau' && /Hand$/.test(p.shape) ? nets.Stoff_Blau.mat : n.mat;
    return add(parent, n.geo.clone().scale(f(0), f(1), f(2)), cloth, m, shadow);
  };
  const add = (parent, g, mat, m, shadow) => { const x = new T.Mesh(g, mat); x.applyMatrix4(m); x.castShadow = shadow; x.receiveShadow = true; parent.add(x); return x; };
  const lamps = [];
  for (const k of kids) {
    const q = k.properties; if (q.Transparency === 1) continue;
    const o = q.CFrame.CFrame.orientation, t = q.CFrame.CFrame.position, pool = k.name === 'Pool', wedge = k.className === 'WedgePart';
    const m = new T.Matrix4().set(...o[0], t[0], ...o[1], t[1], ...o[2], t[2], 0, 0, 0, 1);
    const g = shape(wedge, q.Shape, q.Size); uv(g, ...q.Size, 10, m);
    add(scene, g, material(q.Material, q.Color, pool || (q.Transparency > 0 && q.Transparency)), m, q.CastShadow !== false);
    if (k.name === 'Lamp') lamps.push(t);
    if (!k.name.startsWith('Detail') && !['Floor', 'Slab', 'Pool', 'Line', 'Barrier', 'Rim'].includes(k.name)) {
      const f = (i, j) => o[i][j] * ((i === 1) !== (j === 1) ? -1 : 1);
      const r = new T.Matrix4().set(f(0, 0), f(0, 1), f(0, 2), t[0], f(1, 0), f(1, 1), f(1, 2), -t[1], f(2, 0), f(2, 1), f(2, 2), t[2], 0, 0, 0, 1);
      if (wedge) r.multiply(new T.Matrix4().makeRotationZ(Math.PI));
      add(scene, g, material(q.Material, q.Color, false), r, false).receiveShadow = false;
    }
    const paint = k.children?.[0]?.children?.[0]?.properties;
    if (paint) {
      const c = Object.assign(document.createElement('canvas'), { width: 1024, height: Math.round(1024 * q.Size[1] / q.Size[0]) }), x = c.getContext('2d');
      x.fillStyle = 'rgb(219,219,209)'; x.textAlign = 'center'; x.textBaseline = 'middle';
      x.font = `bold ${Math.min(c.height * 0.85, 1700 / paint.Text.length)}px "Roboto Condensed","Liberation Sans Narrow",sans-serif`; x.fillText(paint.Text, 512, c.height / 2, 1000);
      const pt = new T.CanvasTexture(c); pt.colorSpace = T.SRGBColorSpace;
      add(scene, new T.PlaneGeometry(q.Size[0], q.Size[1]).rotateY(Math.PI).translate(0, 0, -q.Size[2] / 2 - 0.02), new T.MeshStandardMaterial({ map: pt, transparent: true, roughness: 0.9 }), m, false);
    }
    if (/^(Red|Blue)Flag$/.test(k.name)) {
      const M = (x, y, z) => new T.Matrix4().makeTranslation(t[0] + x, t[1] + y, t[2] + z);
      add(scene, new T.BoxGeometry(0.4, 9, 0.4), material('Metal', [0.8, 0.8, 0.8]), M(0, 4.7, 0), true);
      add(scene, new T.BoxGeometry(4, 2.6, 0.2), material('Fabric', k.name[0] === 'R' ? [0.75, 0.2, 0.17] : [0.19, 0.38, 0.63]), M(2.2, 7.7, 0), true);
    }
  }
  lamps.sort((a, b) => Math.hypot(a[0] - pos[0], a[2] - pos[2]) - Math.hypot(b[0] - pos[0], b[2] - pos[2]));
  for (const l of lamps.slice(0, 6)) { const p = new T.PointLight(0xffe2b0, 260, 34); p.position.set(l[0], l[1] - 0.8, l[2]); scene.add(p); }
  for (const p of gun || []) {
    const c = p.c, m = new T.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1);
    if (p.shape.startsWith('Mesh:')) { net(p, cam, m, false).receiveShadow = false; continue; }
    const g = shape(false, p.shape, p.size); uv(g, ...p.size, 2.2, m);
    const mesh = add(cam, g, material(p.material, p.color, false), m, false); mesh.receiveShadow = false;
  }
  for (const { parts, x, y, z, yaw, glb, bones, skin } of people) {
    const place = new T.Matrix4().makeRotationY(yaw * Math.PI / 180).setPosition(x, y, z);
    if (glb) { // durchgehendes Modell: Knochenlage kommt aus client/Soldier.luau
      const g = await new GLTFLoader().parseAsync(Uint8Array.from(atob(glb), c => c.charCodeAt(0)).buffer, '');
      const mesh = g.scene.getObjectByProperty('isSkinnedMesh', true), rest = new T.Vector3();
      const turn = new T.Matrix4().makeRotationY(Math.PI).scale(new T.Vector3(2.8, 2.8, 2.8)); // glTF schaut nach +Z, Roblox nach -Z
      g.scene.updateMatrixWorld(true);
      const world = mesh.skeleton.bones.map(b => { const c = bones[b.name]; if (!c) throw Error('Knochen fehlt: ' + b.name);
        return place.clone().multiply(new T.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1)).multiply(turn); });
      mesh.skeleton.bones.forEach((b, i) => { b.matrixWorld.copy(world[i]); b.updateMatrixWorld = b.updateWorldMatrix = () => {}; });
      mesh.bindMode = 'detached'; mesh.bindMatrix.identity(); mesh.bindMatrixInverse.identity(); mesh.frustumCulled = false; mesh.castShadow = mesh.receiveShadow = true;
      mesh.matrixAutoUpdate = false; mesh.matrix.identity(); if (skin) { const t = await new T.TextureLoader().loadAsync(skin); t.colorSpace = T.SRGBColorSpace; t.flipY = false; mesh.material.map = t; }
      mesh.material.map.anisotropy = 8; scene.add(mesh);
    }
    for (const p of parts) {
      const c = p.c, m = place.clone().multiply(new T.Matrix4().set(c[3], c[4], c[5], c[0], c[6], c[7], c[8], c[1], c[9], c[10], c[11], c[2], 0, 0, 0, 1));
      if (p.shape.startsWith('Mesh:')) { net(p, scene, m, true); continue; }
      const g = shape(false, p.shape, p.size); uv(g, ...p.size, 3, m); add(scene, g, material(p.material, p.color, false), m, true);
    }
  }
  const composer = new EffectComposer(renderer, new T.WebGLRenderTarget(W, H, { samples: 4, type: T.HalfFloatType }));
  composer.addPass(new RenderPass(scene, cam));
  const ao = new GTAOPass(scene, cam, W, H); ao.updateGtaoMaterial({ radius: 2.2, distanceExponent: 1.4, thickness: 2, scale: 1.3, samples: 24 }); composer.addPass(ao);
  composer.addPass(new UnrealBloomPass(new T.Vector2(W, H), 0.28, 0.5, 1.0));
  composer.addPass(new OutputPass());
  composer.render();
};
