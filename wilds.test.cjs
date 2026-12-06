const assert=require('node:assert/strict');
const {test}=require('node:test');
const vm=require('node:vm');
const fs=require('node:fs'),path=require('node:path');
const html=fs.readFileSync(path.join(__dirname,'wilds.html'),'utf8');
const parts=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m=>m[1]);
for(const p of parts)new vm.Script(p);
const w=new Function(parts[0]+'\nreturn Wild')();
test('all worlds have deterministic, navigable, varied resource maps',()=>{
 for(let world=0;world<3;world++)for(let seed=0;seed<25;seed++){
  const a=w.field(world,seed);assert.deepEqual(a,w.field(world,seed));assert.equal(new Set(a.map(x=>x.id)).size,5);
  for(const item of a){assert(w.safe(item.p,w.worlds[world].rocks,.026));const r=w.route(w.camp,item.p,w.worlds[world].rocks);assert(r);assert(r.every((p,i)=>!i||w.segment(r[i-1],p,w.worlds[world].rocks)));}
 }
});
test('player demonstrator rather than a hard-coded quest rule drives the policy',()=>{
 const a=w.field(0,1),s=w.fresh(),bad=a.find(x=>x.id===4),good=a.find(x=>x.id===0);
 for(let i=0;i<4;i++)w.teach(s,0,a,bad.id);
 assert.equal(w.choose(s,0,a).id,bad.id);
 for(let i=0;i<8;i++)w.teach(s,0,a,good.id);
 assert.equal(w.choose(s,0,a).id,good.id);
 assert.deepEqual(s.lessons,[12,0,0]);assert.deepEqual(s.w[2],[0,0,0,0]);
});
test('trained selections transfer across worlds and held-out layouts; lessons are required',()=>{
 const trained=w.fresh(),untrained=w.fresh();let a=0,b=0,total=0;
 for(let goal=0;goal<3;goal++)for(let seed=0;seed<3;seed++)w.teach(trained,goal,w.field(0,seed),goal);
 for(let world=1;world<3;world++)for(let goal=0;goal<3;goal++)for(let seed=50;seed<80;seed++){
  const f=w.field(world,seed);a+=+(w.choose(trained,goal,f).traits[goal]>=w.min);b+=+(w.choose(untrained,goal,f).traits[goal]>=w.min);total++;
 }
 console.log(JSON.stringify({trained:a,untrained:b,total}));assert(a/total>.90);assert(a>b+60);
});
test('only solo success earns a seal; state persists through serialization',()=>{
 const s=w.fresh(),item=w.field(1,15).find(x=>x.id===1);
 assert.equal(w.deliver(s,1,1,item,false).newBadge,false);
 assert.equal(w.deliver(s,1,1,item,true).newBadge,true);
 assert.equal(w.deliver(s,1,1,item,true).newBadge,false);
 assert.deepEqual(w.restore(JSON.parse(JSON.stringify(s))),s);
 assert.deepEqual(w.restore({w:[]}),w.fresh());
});
