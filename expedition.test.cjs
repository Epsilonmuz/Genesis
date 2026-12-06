const assert=require('node:assert/strict');
const {test}=require('node:test');
const vm=require('node:vm'),fs=require('node:fs'),path=require('node:path');
const html=fs.readFileSync(path.join(__dirname,'expedition.html'),'utf8');
const src=[...html.matchAll(/<script>([\s\S]*?)<\/script>/g)].map(m=>m[1]);
for(const p of src)new vm.Script(p);
const e=new Function(src[0]+'\nreturn Expedition')();
function play(c,plan){let s=e.start(c);const lessons=[];for(const k of plan){lessons.push(e.example(c,s,k));s=e.apply(c,s,k);assert(s);}return{s,lessons};}
function solo(c,d){let s=e.start(c),seen={};while(!e.ended(c,s)){const a=e.infer(c,s,d,seen);if(!a)break;seen[s.site+':'+a.key]=(seen[s.site+':'+a.key]||0)+1;s=e.apply(c,s,a.key);assert(s);}return s;}
test('both difficulty levels are winnable across 72 forecasts; Blackout requires power',()=>{
 for(const hard of [false,true])for(let world=0;world<3;world++)for(let n=0;n<12;n++){
  const c=e.scenario(world,n,hard),route=e.hint(c,e.start(c));
  assert(route&&route.length<c.limit);assert(route.includes('fiber')&&route.includes('craft')&&route.includes('beacon'));
  assert.equal(route.includes('power'),hard);assert(e.won(play(c,route).s));
 }
});
test('different decisions have physical costs; a storm can block a shortcut',()=>{
 const c=e.scenario(0,0,true),s={...e.start(c),site:6,turn:1};
 c.weather[1]=2;assert.equal(e.apply(c,s,'go:7'),null);
 c.weather[1]=1;const n=e.apply(c,s,'go:7');assert(n);assert.equal(n.water,s.water-1);assert.equal(n.energy,s.energy-1);
 assert.equal(e.apply(c,{...n,kit:1,power:0},'beacon'),null);
 assert(e.apply(c,{...n,kit:1,power:1},'beacon').lit);
});
test('an untrained creature asks for help; teaching two different win routes changes its choices',()=>{
 const c=e.scenario(0,0,true),s=e.start(c);
 assert.equal(e.infer(c,s,[]),null);
 const route=e.hint(c,s),a=play(c,route).lessons;
 const first='go:1',later=e.apply(c,s,first),follow=e.hint(c,later);
 assert(follow);const b=play(c,[first,...follow]).lessons;
 assert.notEqual(e.infer(c,s,a).key,e.infer(c,s,b).key);
 assert(e.won(solo(c,a)));assert(e.won(solo(c,b)));
});
test('a taught policy chooses only legal moves under a changed storm and can finish some transfers',()=>{
 let wins=0,adapted=0;
 for(let region=0;region<3;region++){
  const c=e.scenario(region,0,true);let d=[];
  for(const n of [0,1,2]){const k=e.scenario(region,n,true);d.push(...play(k,e.hint(k,e.start(k))).lessons);}
  for(let n=3;n<15;n++){
   const k=e.scenario(region,n,true),a=e.infer(k,e.start(k),d);
   if(a?.reason.startsWith('Adapted'))adapted++;
   wins+=Number(e.won(solo(k,d)));
  }
 }
 console.log(JSON.stringify({wins,adapted,total:36}));assert(adapted===36);assert(wins>0);
});
