const {test}=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const vm=require('node:vm');
const path=require('node:path');
const html=fs.readFileSync(path.join(__dirname,'cortex.html'),'utf8');
const scripts=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];
for(const [,source] of scripts)new vm.Script(source);
const n=new Function(scripts[0][1]+'\nreturn Neuro')();
test('neuron types, deterministic spikes, synaptic delay and action potentials',()=>{
 const net=n.circuit(17);
 assert(net.edges.every(e=>e.i!==e.j && e.d>=2 && e.d<=11 && (e.w>0)===(e.i<n.E)));
 const rec=n.run(net,0,56,19,{record:true});
 assert.deepEqual(rec,n.run(net,0,56,19,{record:true}));
 assert(rec.frames.flat().length>0);
 assert.deepEqual([...rec.frames.slice(0,rec.first).flat()],[]);
 assert.equal(rec.second-rec.first,56);
 assert(n.run(net,0,56,19,{record:true,blank:true,probe:51}).frames[84].includes(51));
});
test('same instantaneous cue response; removing the loop removes persistent activity',()=>{
 const plus=n.legacy(1,32),minus=n.legacy(-1,32),off=n.legacy(1,32,false);
 assert.equal(plus[0],off[0]);assert(plus[32]>.6);assert.equal(plus[32],-minus[32]);
 assert(off.slice(1).every(v=>v===0));
});
test('synaptic credit reverses with order and decays with reward delay',()=>{
 assert.equal(n.pairTrace(10,0),-n.pairTrace(-10,0));
 assert.equal(n.pairTrace(0,0),0);
 assert(n.pairTrace(10,500)<n.pairTrace(10,50));
});
test('predeclared seeds 1–12: matched controls, held-out gaps, reproducible scores',()=>{
 assert(n.held.every(g=>!n.delays.includes(g)));
 let trained=0,random=0,total=0,ablated=0;
 for(let seed=1;seed<=12;seed++){
  const a=n.model(seed),b=n.model(seed),c=n.model(seed);
  assert.equal(n.evaluate(a).accuracy,.5);
  n.train(a,400); n.train(b,400,'shuffle'); n.train(c,400,'normal',{recurrent:false});
  const e=n.evaluate(a),f=n.evaluate(b),g=n.evaluate(c,{recurrent:false});
  trained+=e.correct;random+=f.correct;ablated+=g.correct;total+=e.total;
 }
 console.log(JSON.stringify({seeds:12,trained,random,ablated,total}));
 assert(trained/total>.9);
 assert(trained/total-random/total>.3);
});
test('evolved Genesis-style recall relies on persistent neural state',()=>{
 let hits=0,reset=0,total=0,min=96;
 for(let seed=1;seed<=12;seed++){
  const e=n.evolve(seed);for(let i=0;i<60;i++)n.generation(e);
  const a=n.recallTest(e),b=n.recallTest(e,true);
  total+=a.total;hits+=a.right;reset+=b.right;min=Math.min(min,a.right);
 }
 console.log(JSON.stringify({evolvedRecall:hits,reset,total,weakestSeed:min}));
 assert(hits/total>.9);assert.equal(reset,total/2);assert(min>=66);
});
