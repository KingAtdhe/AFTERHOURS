import assert from 'node:assert/strict';
import { promises as fs } from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { execFileSync, spawnSync } from 'node:child_process';
import { fileURLToPath } from 'node:url';
import { Document, NodeIO } from '@gltf-transform/core';
import { ALL_EXTENSIONS } from '@gltf-transform/extensions';
import { meshopt } from '@gltf-transform/functions';
import { MeshoptEncoder, MeshoptDecoder } from 'meshoptimizer';

const temp = await fs.mkdtemp(path.join(os.tmpdir(), 'afterhours-tripo-test-'));
const source = path.join(temp, 'source.glb'), output = path.join(temp, 'decoded.glb');
try {
  const doc = new Document(), buffer = doc.createBuffer();
  const accessor = (type, array) => doc.createAccessor().setType(type).setArray(array).setBuffer(buffer);
  const root = doc.createNode('Hips');
  const skin = doc.createSkin('FixtureRig').addJoint(root).setSkeleton(root).setInverseBindMatrices(accessor('MAT4', new Float32Array([1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1])));
  const mesh = doc.createMesh('FixtureMesh').addPrimitive(doc.createPrimitive()
    .setAttribute('POSITION', accessor('VEC3', new Float32Array([0,0,0, 1,0,0, 0,1,0])))
    .setAttribute('NORMAL', accessor('VEC3', new Float32Array([0,0,1, 0,0,1, 0,0,1])))
    .setAttribute('JOINTS_0', accessor('VEC4', new Uint16Array(12)))
    .setAttribute('WEIGHTS_0', accessor('VEC4', new Float32Array([1,0,0,0, 1,0,0,0, 1,0,0,0])))
    .setIndices(accessor('SCALAR', new Uint16Array([0,1,2]))));
  doc.createScene('Fixture').addChild(root).addChild(doc.createNode('Character').setMesh(mesh).setSkin(skin));
  for (const [name, distance] of [['provider_idle',0],['provider_walk',2]]) {
    const sampler = doc.createAnimationSampler().setInput(accessor('SCALAR', new Float32Array([0,0.5,1])))
      .setOutput(accessor('VEC3', new Float32Array([0,0,0, 0,0,distance/2, 0,0,distance]))).setInterpolation('LINEAR');
    const channel = doc.createAnimationChannel().setSampler(sampler).setTargetNode(root).setTargetPath('translation');
    doc.createAnimation(name).addSampler(sampler).addChannel(channel);
  }
  await Promise.all([MeshoptEncoder.ready,MeshoptDecoder.ready]);
  await doc.transform(meshopt({encoder:MeshoptEncoder,level:'medium'}));
  const io = new NodeIO().registerExtensions(ALL_EXTENSIONS).registerDependencies({'meshopt.encoder':MeshoptEncoder,'meshopt.decoder':MeshoptDecoder});
  await io.write(source, doc);
  const prepare = fileURLToPath(new URL('./prepare.mjs',import.meta.url));
  const run = (args) => spawnSync(process.execPath,[prepare,...args],{encoding:'utf8'});
  assert.notEqual(run([source, path.join(temp,'blocked.glb'),'--animation-names','idle']).status,0,'incomplete animation mapping rejected');
  const report = JSON.parse(execFileSync(process.execPath,[prepare,source,output,'--require-rig','--require-animation','--max-triangles','1','--animation-names','idle,walk'],{encoding:'utf8'}));
  assert.equal(report.triangles,1);
  assert.deepEqual(report.animations.map(a=>a.name),['idle','walk']);
  assert.equal(report.skins[0].joints,1);
  assert.deepEqual(report.rootMotion[1].rootCandidateTracks[0].displacement,[0,0,2]);
  assert.equal(report.rootMotion[1].rootCandidateTracks[0].samples.length,3);
  assert.notEqual(run([source,output]).status,0,'verified output cannot be overwritten');
  assert.notEqual(run([source,source]).status,0,'source cannot be overwritten');

  // The runtime in-place rule is deliberately rig/clip-specific. Build a
  // verified-layout fixture with non-zero start offsets, linear travel, sway
  // and vertical lift; verify that only the permitted horizontal keys change.
  assert.notEqual(run([source,path.join(temp,'wrong-rig.glb'),'--in-place-mixamo']).status,0);
  const mix = new Document(), mb = mix.createBuffer();
  const ma = (type, arr) => mix.createAccessor().setType(type).setArray(arr).setBuffer(mb);
  const hips = mix.createNode('mixamorig:Hips'), armature = mix.createNode('Armature').addChild(hips);
  const rig = mix.createSkin('FixtureMixamo').addJoint(hips).setSkeleton(hips)
    .setInverseBindMatrices(ma('MAT4',new Float32Array([1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1])));
  const model = mix.createMesh('FixtureMesh').addPrimitive(mix.createPrimitive()
    .setAttribute('POSITION',ma('VEC3',new Float32Array([0,0,0,1,0,0,0,1,0])))
    .setAttribute('JOINTS_0',ma('VEC4',new Uint16Array(12)))
    .setAttribute('WEIGHTS_0',ma('VEC4',new Float32Array([1,0,0,0,1,0,0,0,1,0,0,0])))
    .setIndices(ma('SCALAR',new Uint16Array([0,1,2]))));
  mix.createScene().addChild(armature).addChild(mix.createNode('Character').setMesh(model).setSkin(rig));
  const names=['idle','walk','run','wave','dance','sit'];
  for (const [i,name] of names.entries()) {
    const distance=i===1 ? 2 : i===2 ? 3 : 0.1;
    const ms=mix.createAnimationSampler().setInput(ma('SCALAR',new Float32Array([0,0.5,1])))
      .setOutput(ma('VEC3',new Float32Array([0.25,0.5,0.2,0.25+distance/2+0.03,0.7,0.25,0.25+distance,0.5,0.2]))).setInterpolation('LINEAR');
    const mc=mix.createAnimationChannel().setSampler(ms).setTargetNode(hips).setTargetPath('translation');
    mix.createAnimation(name).addSampler(ms).addChannel(mc);
  }
  const mobileSrc=path.join(temp,'mixamo.glb'), mobileOut=path.join(temp,'in-place.glb');
  await io.write(mobileSrc,mix);
  const motion=JSON.parse(execFileSync(process.execPath,[prepare,mobileSrc,mobileOut,'--in-place-mixamo'],{encoding:'utf8'}));
  assert.deepEqual(motion.rootMotionEdits.map(e=>e.policy),['pin-horizontal-to-rest','remove-linear-horizontal-drift','remove-linear-horizontal-drift','unchanged','pin-horizontal-to-rest','unchanged']);
  for (const name of names) {
    const before=motion.rootMotionBefore.find(x=>x.animation===name).rootCandidateTracks[0];
    const after=motion.rootMotion.find(x=>x.animation===name).rootCandidateTracks[0];
    assert.deepEqual(after.samples.map(s=>s.translation[1]),before.samples.map(s=>s.translation[1]),'vertical motion retained');
    if (['wave','sit'].includes(name)) assert.deepEqual(after,before,'wave/sit untouched');
    else {
      assert.deepEqual([after.start[0],after.start[2],after.end[0],after.end[2]],[0,0,0,0]);
      if (['walk','run'].includes(name)) assert.ok(Math.abs(after.samples[1].translation[0]-0.03)<1e-6,'cyclic sway retained');
      else assert.deepEqual(after.samples.map(s=>[s.translation[0],s.translation[2]]),[[0,0],[0,0],[0,0]]);
    }
  }
  console.log('TRIPO ASSET TOOLS PASS');
} finally { await fs.rm(temp,{recursive:true,force:true}); }
