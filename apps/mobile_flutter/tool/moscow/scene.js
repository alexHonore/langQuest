import * as T from 'three';
import { canvasMap, makeShadow, disposeGeometry } from './shapes.js';
import { person, dog } from './cast.js';
import { district } from './district.js';

// One WebGL surface behind Flutter's gesture, navigation and accessibility layers.
// All simulation runs in Dart: no requestAnimationFrame or timer on hidden pages.
window.langQuestStage = function (canvas, editor) {
  const renderer = new T.WebGLRenderer({
    canvas,
    antialias: true,
    powerPreference: 'low-power',
    alpha: false,
  });
  renderer.outputColorSpace = T.SRGBColorSpace;
  const scene = new T.Scene();
  const mat = new T.MeshLambertMaterial({ vertexColors: true });
  const shadow = makeShadow();
  const sun = new T.DirectionalLight(0xffedd7, 2.45);
  sun.position.set(14, 22, 6);
  sun.target.position.set(-2, 0, -7);
  const white = new T.HemisphereLight(0xfff8ff, 0xffccb6, 2.02);
  const rim = new T.DirectionalLight(0xcbe3ff, 0.84);
  rim.position.set(-7, 6, -9);
  scene.add(white, sun, sun.target, rim);
  const cam = editor
    ? new T.OrthographicCamera(-1, 1, 1, -1, 0.01, 32)
    : new T.PerspectiveCamera(50, 1, 0.08, 95);
  let update, player, back, puppy, indicator, leash;
  const actors = [];
  if (editor) {
    cam.position.set(0, 1.86, 6);
    cam.lookAt(0, 0.966, 0);
    scene.background = canvasMap(4, 256, (c) => {
      const g = c.createLinearGradient(0, 0, 0, 256);
      g.addColorStop(0, '#ffeed7');
      g.addColorStop(0.44, '#fffbec');
      g.addColorStop(0.82, '#ffe1c1');
      g.addColorStop(1, '#ffeed7');
      c.fillStyle = g;
      c.fillRect(0, 0, 4, 256);
    });
  } else {
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = T.PCFSoftShadowMap;
    renderer.shadowMap.autoUpdate = false;
    renderer.shadowMap.needsUpdate = true;
    sun.castShadow = true;
    sun.shadow.mapSize.set(1536, 1536);
    Object.assign(sun.shadow.camera, {
      left: -19,
      right: 19,
      bottom: -20,
      top: 20,
      near: 0.5,
      far: 62,
    });
    sun.shadow.bias = -0.00029;
    sun.shadow.normalBias = 0.023;
    update = district(scene, mat, shadow);
    for (let i = 1; i <= 4; i++) actors.push(person(scene, mat, shadow, i));
    puppy = dog(scene, mat, shadow);
    leash = new T.Mesh(
      new T.CylinderGeometry(0.009, 0.009, 1, 6),
      new T.MeshLambertMaterial({ color: 0x683324 }),
    );
    scene.add(leash);
    const map = canvasMap(148, 132, (c) => {
      c.fillStyle = 'white';
      c.beginPath();
      c.roundRect(3, 4, 142, 103, 48);
      c.fill();
      c.beginPath();
      c.moveTo(51, 102);
      c.lineTo(73, 130);
      c.lineTo(94, 102);
      c.fill();
      c.fillStyle = '#6553ED';
      for (const x of [37, 74, 111]) {
        c.beginPath();
        c.arc(x, 55, 10, 0, Math.PI * 2);
        c.fill();
      }
    });
    indicator = new T.Sprite(
      new T.SpriteMaterial({ map, sizeAttenuation: false, depthTest: false, depthWrite: false }),
    );
    indicator.renderOrder = 3;
    scene.add(indicator);
  }
  // A soft shadow on the pavement follows each moving character without
  // regenerating the district shadow map every frame.
  const footprints = [];
  if (!editor) {
    const map = canvasMap(128, 256, (c) => {
      c.fillStyle = '#35204e';
      c.filter = 'blur(3px)';
      c.beginPath();
      c.ellipse(64, 59, 35, 41, 0, 0, Math.PI * 2);
      c.roundRect(33, 85, 62, 88, 24);
      for (const x of [37, 68]) c.roundRect(x, 154, 22, 81, 9);
      c.fill();
    });
    const material = new T.MeshBasicMaterial({
      map,
      transparent: true,
      opacity: 0.36,
      depthWrite: false,
    });
    for (let i = 0; i < 5; i++) {
      const plane = new T.Mesh(new T.PlaneGeometry(1.18, 2.18), material);
      plane.rotation.order = 'YXZ';
      plane.rotation.x = -Math.PI / 2;
      plane.rotation.y = 0.888;
      scene.add(plane);
      footprints.push(plane);
    }
  }
  let lastFrame = 0,
    slow = 0,
    reduced = false;
  let lastStyle = '',
    size = '',
    alive = true;
  const anchor = new T.Vector3(),
    tip = new T.Vector3(),
    up = new T.Vector3(0, 1, 0);
  const clearActor = (actor) => {
    if (actor) disposeGeometry(actor.frame);
  };
  function render(raw) {
    if (!alive) return;
    const state = JSON.parse(raw),
      { w, h, look, saver } = state;
    const style = JSON.stringify(look);
    if (style !== lastStyle) {
      lastStyle = style;
      clearActor(player);
      clearActor(back);
      player = person(scene, mat, shadow, 0, look);
      if (editor) back = person(scene, mat, shadow, 0, look);
    }
    // Let low-end devices settle at a lower resolution if they repeatedly
    // miss the 30 Hz idle rate. Ignore one-off stalls during navigation.
    if (!editor && !saver && !reduced) {
      const now = performance.now(),
        elapsed = now - lastFrame;
      lastFrame = now;
      if (elapsed < 350) slow = Math.max(0, slow + (elapsed > 46 ? 1 : -1));
      if (slow >= 16) reduced = true;
    }
    const nextSize = [w, h, saver, reduced].join('-');
    if (nextSize !== size) {
      const ratio = Math.min(
        devicePixelRatio || 1,
        saver ? 1 : reduced ? 1.25 : 2,
        Math.sqrt((saver ? 420000 : reduced ? 590000 : 1220000) / (w * h)),
      );
      renderer.setPixelRatio(ratio);
      renderer.setSize(w, h, false);
      if (!editor) renderer.shadowMap.enabled = !saver;
      size = nextSize;
    }
    if (editor) {
      const half = Math.max(1.178, (1.21 * h) / w);
      cam.left = (-half * w) / h;
      cam.right = -cam.left;
      cam.top = half;
      cam.bottom = -half;
      cam.updateProjectionMatrix();
      const gap = Math.min(0.888, cam.right * 0.496);
      player.pose([-gap, 0, (state.turn ? 0 : Math.PI) - 0.235, 0], 0);
      back.pose([gap, 0, (state.turn ? Math.PI : 0) + 0.235, 0], 0);
    } else {
      const [heading, f, horizon, d, eye, targetX, targetZ] = state.camera;
      const [x, z] = state.cast[0];
      const cx = targetX - d * Math.sin(heading),
        cz = targetZ - d * Math.cos(heading);
      cam.position.set(cx, eye, -cz);
      cam.rotation.y = -heading;
      const projection = cam.projectionMatrix.elements;
      projection[0] = (2 * f) / w;
      projection[5] = (2 * f) / h;
      projection[9] = (2 * horizon) / h - 1;
      cam.projectionMatrixInverse.copy(cam.projectionMatrix).invert();
      const time = state.time;
      player.pose(state.cast[0], time);
      const partner = state.partner == null ? null : state.cast[state.partner + 1];
      // A passer-by can walk through the shot. Cull it only while it is
      // between the camera and one of the two people in conversation.
      function blocks(ax, az, person, radius) {
        const dx = person[0] - cx,
          dz = person[1] - cz;
        const fraction = ((ax - cx) * dx + (az - cz) * dz) / (dx * dx + dz * dz);
        return (
          fraction > 0 &&
          fraction < 0.99 &&
          Math.hypot(ax - cx - dx * fraction, az - cz - dz * fraction) < radius
        );
      }
      for (let i = 0; i < 4; i++) {
        const pose = state.cast[i + 1],
          actor = actors[i];
        const active = state.partner === i;
        actor.frame.visible =
          active ||
          !(
            blocks(pose[0], pose[1], state.cast[0], 0.8) ||
            (partner && blocks(pose[0], pose[1], partner, 0.79))
          );
        actor.pose(pose, time, active ? state.voice : 0, active ? state.focus : 0);
      }
      for (let i = 0; i < footprints.length; i++) {
        const plane = footprints[i],
          p = state.cast[i];
        plane.visible = !saver && (i === 0 || actors[i - 1].frame.visible);
        plane.position.set(p[0] - 0.61, 0.008, -p[1] - 0.504);
      }
      puppy.pose(state.cast[1]);
      puppy.frame.visible = leash.visible = actors[0].frame.visible;
      anchor.set(0.297, 0.655, 0.072);
      actors[0].frame.localToWorld(anchor);
      tip.copy(puppy.frame.position);
      tip.y += 0.28;
      leash.position.lerpVectors(anchor, tip, 0.5);
      leash.scale.y = tip.distanceTo(anchor);
      leash.quaternion.setFromUnitVectors(up, tip.sub(anchor).normalize());
      indicator.visible = state.near != null && actors[state.near].frame.visible;
      if (indicator.visible) {
        const pose = state.cast[state.near + 1];
        indicator.position.set(pose[0], 2.181 + 0.033 * Math.sin(time * 2.7), -pose[1]);
        indicator.scale.set(39 / f, 34 / f, 1);
      }
      update(x, z, cx, cz, blocks, state.cast[0], partner, state.partner === 2);
    }
    renderer.render(scene, cam);
  }
  function dispose() {
    if (!alive) return;
    alive = false;
    const mats = new Set([mat, shadow]);
    scene.traverse((o) => {
      o.geometry?.dispose();
      if (o.material) mats.add(o.material);
    });
    for (const m of mats) {
      m.map?.dispose();
      m.dispose();
    }
    scene.background.dispose();
    sun.shadow.dispose();
    renderer.dispose();
    renderer.forceContextLoss();
  }
  return { render, dispose };
};
