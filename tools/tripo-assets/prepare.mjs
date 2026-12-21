#!/usr/bin/env node
/** Decode Tripo's geometry for Godot and Blender, with loss/regression checks. */
import { createHash } from 'node:crypto';
import { promises as fs } from 'node:fs';
import path from 'node:path';
import { NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { dequantize, getBounds } from '@gltf-transform/functions';
import { MeshoptDecoder } from 'meshoptimizer';
import validator from 'gltf-validator';

const blocked = new Set(['EXT_meshopt_compression', 'KHR_mesh_quantization']);
const fail = (message) => { throw new Error(message); };
const sha = (bytes) => bytes ? createHash('sha256').update(bytes).digest('hex') : null;
const arrayHash = (accessor) => {
  const array = accessor?.getArray();
  return array && sha(new Uint8Array(array.buffer, array.byteOffset, array.byteLength));
};

// A game asset must be a self-contained GLB with no URL/local-file dependencies.
function parseGLB(bytes) {
  if (bytes.length < 20 || bytes.readUInt32LE(0) !== 0x46546c67 ||
      bytes.readUInt32LE(4) !== 2 || bytes.readUInt32LE(8) !== bytes.length ||
      bytes.readUInt32LE(16) !== 0x4e4f534a) fail('Malformed GLB 2.0');
  const jsonLength = bytes.readUInt32LE(12);
  if (20 + jsonLength > bytes.length) fail('Invalid GLB JSON length');
  const gltf = JSON.parse(bytes.subarray(20, 20 + jsonLength).toString('utf8'));
  if ([...(gltf.buffers || []), ...(gltf.images || [])].some(x => 'uri' in x))
    fail('Asset contains a non-embedded resource; use a self-contained GLB');
  return gltf;
}

function summarize(doc) {
  const root = doc.getRoot();
  const meshes = root.listMeshes().map(mesh => ({ name: mesh.getName(), primitives: mesh.listPrimitives().map(p => {
    const position = p.getAttribute('POSITION');
    if (!position || p.getMode() !== 4) fail('Only indexed/unindexed triangle primitives are supported');
    const count = p.getIndices()?.getCount() ?? position.getCount();
    if (count < 3 || count % 3 !== 0) fail('Invalid triangle count');
    return {
      vertices: position.getCount(), triangles: count / 3,
      indices: arrayHash(p.getIndices()),
      attributes: p.listSemantics().sort().map(key => [key, p.getAttribute(key).getCount()]),
      hasSkin: Boolean(p.getAttribute('JOINTS_0') && p.getAttribute('WEIGHTS_0')),
      joints: arrayHash(p.getAttribute('JOINTS_0')),
      morphTargets: p.listTargets().length,
      material: p.getMaterial()?.getName() ?? null,
    };
  }) }));
  const textures = root.listTextures().map(texture => ({
    name: texture.getName(), size: texture.getSize(), mime: texture.getMimeType(),
    hash: sha(texture.getImage()),
  }));
  const materials = root.listMaterials().map(m => ({ name: m.getName(),
    baseColor: sha(m.getBaseColorTexture()?.getImage()), normal: sha(m.getNormalTexture()?.getImage()),
    metallicRoughness: sha(m.getMetallicRoughnessTexture()?.getImage()),
    occlusion: sha(m.getOcclusionTexture()?.getImage()), emissive: sha(m.getEmissiveTexture()?.getImage()),
  }));
  const skins = root.listSkins().map(skin => ({ name: skin.getName(),
    joints: skin.listJoints().map(joint => joint.getName()),
    bindMatrices: arrayHash(skin.getInverseBindMatrices()),
  }));
  const animations = root.listAnimations().map(anim => ({ name: anim.getName(),
    channels: anim.listChannels().map(ch => {
      const sampler = ch.getSampler();
      return { node: ch.getTargetNode()?.getName(), target: ch.getTargetPath(),
        interpolation: sampler?.getInterpolation(), time: arrayHash(sampler?.getInput()),
        values: arrayHash(sampler?.getOutput()), keys: sampler?.getInput()?.getCount(),
        duration: sampler?.getInput()?.getMax([])?.[0] ?? 0 };
    }),
  }));
  return { meshes, textures, materials, skins, animations,
    triangles: meshes.reduce((n, m) => n + m.primitives.reduce((t, p) => t + p.triangles, 0), 0) };
}

function equal(before, after, key) {
  if (JSON.stringify(before[key]) !== JSON.stringify(after[key]))
    fail(`Conversion changed ${key}; master input was preserved`);
}

function parseArgs(args) {
  if (args.length < 2) fail('Usage: node tools/tripo-assets/prepare.mjs SOURCE.glb OUTPUT.glb [--max-triangles N] [--max-texture N] [--require-pbr] [--require-rig] [--require-animation] [--animation-names idle,walk,...] [--in-place-mixamo]');
  const [source, output, ...opts] = args;
  const limits = {};
  for (let i=0; i<opts.length; i++) {
    const key = opts[i];
    if (['--max-triangles','--max-texture'].includes(key)) {
      const value = Number(opts[++i]);
      if (!Number.isSafeInteger(value) || value < 1) fail(`Invalid ${key} value`);
      limits[key] = value;
    } else if (key === '--animation-names') {
      const names = opts[++i]?.split(',');
      if (!names?.length || names.some(s => !/^[a-z][a-z0-9_]*$/.test(s)) || new Set(names).size !== names.length)
        fail('Animation names must be distinct lowercase identifier names, comma-separated');
      limits[key] = names;
    } else if (['--require-pbr','--require-rig','--require-animation','--in-place-mixamo'].includes(key)) {
      limits[key] = true;
    } else fail(`Unknown flag: ${key}`);
  }
  return { source: path.resolve(source), output: path.resolve(output), limits };
}

function checkBudget(report, limits) {
  if (!report.triangles) fail('No triangles in mesh');
  if (limits['--max-triangles'] && report.triangles > limits['--max-triangles']) fail(`Triangle budget exceeded (${report.triangles})`);
  if (report.textures.some(t => !t.size || !t.hash)) fail('Invalid or missing embedded texture');
  if (limits['--max-texture'] && report.textures.some(t => Math.max(...t.size) > limits['--max-texture'])) fail('Texture size budget exceeded');
  if (limits['--require-pbr'] && (!report.materials.length || report.materials.some(m => !m.baseColor || !m.normal || !m.metallicRoughness))) fail('Expected base-color, normal and metallic-roughness textures');
  if (limits['--require-rig'] && (!report.skins.length || report.skins.some(s => s.joints.length === 0) || !report.meshes.some(m => m.primitives.some(p => p.hasSkin)))) fail('Expected a weighted mesh and a nonempty skeleton');
  if (limits['--require-animation'] && !report.animations.some(a => a.channels.some(c => c.keys > 1 && c.duration > 0))) fail('Expected an animation clip with multiple timed keys');
}

// All reported translations are in GLTF node-local coordinates. The optional in-place
// pass below is restricted to the verified Mixamo rig and six known clips.
function motionReport(doc) {
  const root = doc.getRoot();
  const candidates = new Set();
  for (const skin of root.listSkins()) {
    const joints = new Set(skin.listJoints());
    for (const joint of joints) {
      if (/hips|pelvis|root/i.test(joint.getName())) candidates.add(joint);
      if (!joints.has(joint.getParentNode())) {
        let parent = joint;
        while (parent) { candidates.add(parent); parent = parent.getParentNode(); }
      }
    }
  }
  for (const node of root.listNodes()) {
    if (!node.getParentNode() || /hips|pelvis|root/i.test(node.getName())) candidates.add(node);
    if (node.getSkin()) {
      let parent = node;
      while (parent) { candidates.add(parent); parent = parent.getParentNode(); }
    }
  }
  return root.listAnimations().map(anim => {
    const translationChannels = anim.listChannels().filter(ch => ch.getTargetPath() === 'translation');
    const tracks = translationChannels.filter(ch => candidates.has(ch.getTargetNode())).map(ch => {
      const sampler = ch.getSampler();
      const input = sampler.getInput();
      const output = sampler.getOutput();
      const keyCount = input.getCount();
      const cubic = sampler.getInterpolation() === 'CUBICSPLINE';
      const sample = i => output.getElement(cubic ? i * 3 + 1 : i, []);
      const start = sample(0), end = sample(keyCount - 1);
      const min = [...start], max = [...start];
      for (let i=0; i<keyCount; i++) {
        const v=sample(i);
        for (let j=0; j<3; j++) { min[j] = Math.min(min[j],v[j]); max[j] = Math.max(max[j],v[j]); }
      }
      return {node: ch.getTargetNode()?.getName(), start, end, min, max, displacement: end.map((v,j)=>v-start[j]),
        samples: [...new Set([0, ...[0.25,0.5,0.75].map(f => Math.round((keyCount-1)*f)), keyCount-1])].map(i=>({seconds:input.getElement(i,[])[0], translation:sample(i)}))};
    });
    return {animation:anim.getName(), translationChannels:translationChannels.length, rootCandidateTracks:tracks};
  });
}

/** Prepare only the verified six-clip Mixamo export for a CharacterBody controller.
 *  In walk/run, subtract linear horizontal drift and the start offset, retaining
 *  cyclic sway and all vertical motion; in idle/dance pin the horizontal pelvis
 *  to its bind position. Do not edit wave or sit. No rotation track is changed.
 *  Refuse unknown rig, transform, clip or track layouts instead of guessing. */
function makeInPlace(doc, reference) {
  const root = doc.getRoot();
  const expectedNames = ['idle','walk','run','wave','dance','sit'];
  const anims = root.listAnimations();
  if (JSON.stringify(anims.map(a=>a.getName())) !== JSON.stringify(expectedNames))
    fail('In-place transform requires verified idle,walk,run,wave,dance,sit ordering');
  const hipsNodes = root.listNodes().filter(n => n.getName() === 'mixamorig:Hips');
  const hips = hipsNodes[0];
  const parent = hips?.getParentNode();
  const identity = [1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1];
  if (hipsNodes.length !== 1 || !parent || parent.getName() !== 'Armature' ||
      !parent.getWorldMatrix().every((v,i)=>Math.abs(v-identity[i]) < 1e-6) ||
      !root.listSkins().some(s=>s.listJoints().includes(hips)))
    fail('Unexpected Mixamo hips or armature transform; inspect axes before editing motion');
  const rest = hips.getTranslation();
  const changes = [];
  for (const [i,anim] of anims.entries()) {
    const name=anim.getName();
    const channels=anim.listChannels();
    const tracks=channels.filter(c=>c.getTargetPath()==='translation');
    if (tracks.length!==1 || tracks[0].getTargetNode()!==hips) fail(`Unexpected translation tracks in ${name}`);
    const track=tracks[0], sampler=track.getSampler();
    const time=sampler.getInput(), values=sampler.getOutput();
    const t=time.getArray(), old=values.getArray();
    if (sampler.getInterpolation()!=='LINEAR' || values.getType()!=='VEC3' || !(old instanceof Float32Array) ||
        time.getType()!=='SCALAR' || t.length<2 || old.length!==3*t.length ||
        !t.every((v,k)=>Number.isFinite(v) && (!k || v>t[k-1])) || !old.every(Number.isFinite))
      fail(`Unsupported pelvis track in ${name}`);
    // Every output is referenced by a single animation sampler, apart from the root collection.
    if (root.listAnimations().flatMap(a=>a.listChannels()).filter(c=>c.getSampler().getOutput() === values).length!==1)
      fail(`Shared pelvis track accessor in ${name}`);
    const policy = ['idle','dance'].includes(name) ? 'pin-horizontal-to-rest' :
      ['walk','run'].includes(name) ? 'remove-linear-horizontal-drift' : 'unchanged';
    if (policy==='unchanged') {
      changes.push({animation:name,node:hips.getName(),policy});
      continue;
    }
    const edited=new Float32Array(old);
    for (let k=0;k<t.length;k++) {
      const progress=(t[k]-t[0])/(t[t.length-1]-t[0]);
      for (const j of [0,2]) {
        edited[3*k+j]=policy==='pin-horizontal-to-rest' ? rest[j] :
          rest[j]+old[3*k+j]-old[j]-progress*(old[3*(t.length-1)+j]-old[j]);
      }
      if (edited[3*k+1]!==old[3*k+1]) fail(`Vertical motion changed in ${name}`);
    }
    // Guard the edited clip from unexpectedly large residual horizontal movement.
    const residual=Math.max(...Array.from(t,(_,k)=>Math.hypot(edited[3*k]-rest[0],edited[3*k+2]-rest[2])));
    if (residual>0.15) fail(`Unexpected residual drift ${residual} in ${name}`);
    values.setArray(edited);
    reference.animations[i].channels[channels.indexOf(track)].values=arrayHash(values);
    changes.push({animation:name,node:hips.getName(),policy,restXZ:[rest[0],rest[2]],maxHorizontalOffset:residual});
  }
  return changes;
}

async function main() {
  const {source, output, limits} = parseArgs(process.argv.slice(2));
  if (source === output) fail('Output must not overwrite the source');
  try { await fs.lstat(output); fail('Output already exists; choose a fresh path'); } catch (e) { if (e.code !== 'ENOENT') throw e; }
  const inputBytes = await fs.readFile(source);
  parseGLB(inputBytes);
  await MeshoptDecoder.ready;
  const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.decoder': MeshoptDecoder});
  const doc = await io.readBinary(inputBytes);
  const original = summarize(doc);
  checkBudget(original, limits);
  await doc.transform(dequantize());
  doc.disposeExtension('EXT_meshopt_compression');
  const renames = [];
  if (limits['--animation-names']) {
    const animations = doc.getRoot().listAnimations();
    const names = limits['--animation-names'];
    if (animations.length !== names.length) fail('Animation name mapping must match the verified export order and clip count exactly');
    for (let i=0; i<animations.length; i++) {
      renames.push({index:i, original: animations[i].getName(), normalized:names[i]});
      animations[i].setName(names[i]);
      original.animations[i].name = names[i];
    }
  }
  const motionBefore = motionReport(doc);
  const motionEdits = limits['--in-place-mixamo'] ? makeInPlace(doc, original) : [];
  const motion = motionReport(doc);
  const sceneBounds = doc.getRoot().listScenes().map(s => ({scene:s.getName(), ...getBounds(s)}));
  const restJoints = doc.getRoot().listSkins().flatMap(s => s.listJoints().map(j => ({name:j.getName(), parent:j.getParentNode()?.getName() ?? null, position:j.getWorldTranslation()})));
  const outputBytes = Buffer.from(await io.writeBinary(doc));
  const gltf = parseGLB(outputBytes);
  if ([...(gltf.extensionsRequired || []), ...(gltf.extensionsUsed || [])].some(x => blocked.has(x))) fail('Unsupported compression/quantization extension remains');
  const actual = summarize(await io.readBinary(outputBytes));
  checkBudget(actual, limits);
  for (const key of ['meshes','textures','materials','skins','animations','triangles']) equal(original, actual, key);
  const validation = await validator.validateBytes(new Uint8Array(outputBytes), {maxIssues: 100, uri: path.basename(output)});
  if (validation.issues.numErrors > 0) {
    for (const issue of validation.issues.messages.filter(i => i.severity === 0)) console.error(`${issue.code}: ${issue.message} (${issue.pointer})`);
    fail(`Khronos glTF validation failed (${validation.issues.numErrors} errors)`);
  }
  // Use an atomic create; never silently replace a previously verified asset.
  await fs.mkdir(path.dirname(output), {recursive: true});
  const stage = await fs.mkdtemp(path.join(path.dirname(output), '.prepare-'));
  try {
    const staged = path.join(stage, 'asset.glb');
    await fs.writeFile(staged, outputBytes, {flag: 'wx'});
    await fs.link(staged, output); // Exclusive, atomic publication on the same filesystem.
  } finally { await fs.rm(stage, {recursive: true, force: true}); }
  console.log(JSON.stringify({source, output, bytes: outputBytes.length,
    sourceSha256: sha(inputBytes), sha256: sha(outputBytes),
    triangles: actual.triangles, meshes: actual.meshes.length, materials: actual.materials.length,
    textures: actual.textures.map(({name,size,mime}) => ({name,size,mime})),
    skins: actual.skins.map(({name,joints}) => ({name,joints:joints.length})),
    animations: actual.animations.map(({name,channels}) => ({name,channels:channels.length,duration:Math.max(...channels.map(c=>c.duration),0)})),
    animationRenames: renames, rootMotionBefore:motionBefore, rootMotionEdits:motionEdits, rootMotion:motion, sceneBounds, restJoints,
    validationWarnings: validation.issues.numWarnings }, null, 2));
}
main().catch(e=>{ console.error(`Asset preparation failed: ${e.message}`); process.exitCode = 1; });
