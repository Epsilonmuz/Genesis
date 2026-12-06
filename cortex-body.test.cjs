const fs=require('node:fs');
const path=require('node:path');
const {test}=require('node:test');
const assert=require('node:assert/strict');
const vm=require('node:vm');
const html=fs.readFileSync(path.join(__dirname,'cortex-body.html'),'utf8');
const scripts=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m=>m[1]);
for(const source of scripts)new vm.Script(source);
const b=new Function(scripts[0]+'\nreturn Body')();
const w=new Function(scripts[1].split('const $=')[0]+'\nreturn SPECIMEN')();
test('a fixed body seed is deterministic and real motor commands integrate into movement',()=>{
 assert.equal(w.length,b.W);assert(w.every(Number.isFinite));
 const x=b.body(-1,9413,{clampPose:false});let changed=false,cueGone=false;
 while(!x.done){const y=x.y;b.step(x,w,true);changed ||= y!==x.y&&Math.abs(x.l-x.r)>.02;cueGone ||= x.y>b.VISIBLE&&b.sense(x)[0]===0;}
 assert(changed&&cueGone);assert(x.trail.length>20);
 for(const label of [-1,1]){const a=b.run(w,label,9413,{clampPose:false});const repeat=b.run(w,label,9413,{clampPose:false});assert.equal(a.gate,label);assert.equal(a.x,repeat.x);}
});
test('paired pose and body-perturbation seeds rule out cues from retained body pose',()=>{
 for(let i=0;i<12;i++){
  const a=b.body(-1,i,{reset:true}),z=b.body(1,i,{reset:true});
  for(const j of [a,z])while(!j.handoff&&!j.done)b.step(j,w);
  assert(a.handoff&&z.handoff);
  assert.deepEqual([a.x,a.y,a.ang,a.v,a.spin],[z.x,z.y,z.ang,z.v,z.spin]);
  for(const j of [a,z])while(!j.done)b.step(j,w);
  assert.equal(a.gate,z.gate);assert.equal(a.x,z.x);assert.equal(a.y,z.y);
 }
});
test('evolve 5 independent specimens: held-out physical task and matched neural reset',()=>{
 let continuous=0,intact=0,reset=0,total=0,resetNoGate=0;
 for(const seed of [1,3,17,47,101]){
  const e=b.evolution(seed);for(let i=0;i<72;i++)b.generation(e);
  if(seed===17)assert.deepEqual([...e.best],w);
  const c=b.measure(e.best,{clampPose:false}),m=b.measure(e.best),r=b.measure(e.best,{reset:true});
  continuous+=c.correct;intact+=m.correct;reset+=r.correct;total+=m.total;resetNoGate+=r.noGate;
 }
 console.log(JSON.stringify({continuous,intact,reset,total,resetNoGate}));
 assert(continuous>=100&&intact>=95);assert(reset<=total/2);
});
