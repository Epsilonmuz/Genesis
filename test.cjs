const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict'),{execSync}=require('child_process')
const grab=html=>html.split('<script>').pop().split('</script>')[0]
const src=grab(fs.readFileSync(__dirname+'/index.html','utf8'))
// A forgiving stand-in for the DOM and canvas: any property or call returns another stub, numbers read as 0.
function stub(store={}){const f=function(){};return new Proxy(f,{get(t,k){if(k===Symbol.toPrimitive)return()=>0;if(k==='then')return undefined;if(k===Symbol.iterator)return undefined;if(k in store)return store[k];return store[k]=stub()},set(t,k,v){store[k]=v;return true},apply(){return stub()},construct(){return stub()}})}
const noop=()=>{}
// Seeded Math.random, so two pages can be compared tick for tick. Set __seed to restart the stream.
const SEED=`var __seed=1;Math.random=function(){var a=(__seed=(__seed+0x6D2B79F5)|0);var t=Math.imul(a^(a>>>15),1|a);t=(t+Math.imul(t^(t>>>7),61|t))^t;return((t^(t>>>14))>>>0)/4294967296};\n`
function page(code,extra={}){const elements={},document={getElementById:id=>elements[id]??=stub(),createElement:()=>stub(),querySelectorAll:()=>[],documentElement:stub(),addEventListener:noop}
 const ctx={assert,performance,document,localStorage:{},addEventListener:noop,setInterval:noop,clearInterval:noop,setTimeout:noop,clearTimeout:noop,requestAnimationFrame:noop,confirm:()=>true,alert:noop,console,URL,Blob,...extra}
 vm.createContext(ctx);vm.runInContext(SEED+code,ctx);return ctx}

// Paired untrained baseline. Each condition starts from the same seed.
if(process.argv.includes('--cue-baseline')){
 console.log('seed,positive,negative,silent');
 for(let seed=1;seed<=12;seed++){
  const counts=[1,-1,0].map(v=>vm.runInContext(`
   __seed=${seed};fresh4(40);sync();fieldUI();beginTrial(${v});
   for(let i=0;i<120;i++)tick();
   results[0].d`,page(src)));
  console.log([seed,...counts].join(','));
 }
 process.exit(0);
}

// ---------------------------------------------------------------- 1. old saves keep behaving exactly like the original engine
let baseline=null;try{baseline=grab(execSync('git show 9353c7e:index.html',{cwd:__dirname,encoding:'utf8',stdio:['ignore','pipe','ignore']}))}catch{}
if(baseline){
 const A=page(baseline);vm.runInContext('s.m=12;for(let i=0;i<40;i++)tick();var legacy=pack();__seed=42;for(let i=0;i<550;i++)tick();var outA=JSON.stringify([s.p.map(p=>[p.x,p.y,p.d,p.k,p.u]),s.l])',A)
 const B=page(src);B.legacy=A.legacy;vm.runInContext('var was=restore(legacy);__seed=42;for(let i=0;i<550;i++)tick();var outB=JSON.stringify([s.p.map(p=>[p.x,p.y,p.d,p.k,p.u]),s.l])',B)
 assert.equal(B.was,true,'an original save is recognised');assert.equal(B.outB,A.outA,'an upgraded original save moves, senses and collects exactly as before')
 assert(vm.runInContext('s.p.every(p=>p.a.length===83&&p.a.slice(27).every(v=>v===0))',B),'new wiring starts at zero')
 console.log('ok   original save: 550 ticks identical to the original engine')
}else console.log('skip original-engine comparison (main branch not available)')

// ---------------------------------------------------------------- 2. engine, saves and UI paths
const C=page(src)
vm.runInContext(`
// a fresh page starts a Genesis 4 world; the classic checks below run on a classic world
assert.equal(s.v,4);fresh()
// original baseline checks
assert.equal(s.p.length,160);assert.equal(s.p[0].a.length,83);assert.equal(s.v,2)
assert.equal(wrap(896,900),-4)
s.m=0
const genes=new Set(s.p.map(p=>JSON.stringify(p.a)))
$('step').onclick()
assert.equal(run,false);assert.equal(s.g,2);assert.equal(H[0].t,600)
assert(s.p.every(p=>genes.has(JSON.stringify(p.a))),'zero mutation copies genes exactly')
const data=pack();restore(data);assert.equal(pack(),data,'round trip')
assert.throws(()=>restore('{}'))
$('play').onclick();assert(run);tick();assert.equal(s.t,1);draw()
// collection: a light placed on a swimmer is collected on the next tick and replaced
{const p=s.p[0],k0=p.k;s.l[0]={x:p.x,y:p.y};tick();assert.equal(p.k,k0+1,'collection');assert.equal(p.h,0,'eating resets hunger');assert.equal(s.l.length,s.n)}
// wrapped sensing uses the shortest displacement across the edge
assert.equal(wrap(-890,900),10);assert.equal(wrap(590,600),-10)
{const p=s.p[3];s.l[1]={x:(p.x+895)%900,y:p.y};load(s);sense(p,3,s);assert.equal(TB,1);assert(Math.abs(TX+5)<1e-9,'light just across the edge is 5 units away')}
// signals: a swimmer that calls is heard by the companion beside it
{const a=s.p[0],b=s.p[1];a.a[75]=4;for(let i=69;i<75;i++)a.a[i]=0;tick();assert(a.o>.99,'voice output');
 b.x=(a.x+3)%900;b.y=a.y;load(s);sense(b,1,s);assert.equal(NB,0,'nearest companion found');assert(IN[7]>.99,'hears the call')}
// dashing costs points
{const p=s.p[2];p.a[82]=4;const e0=p.e;tick();assert(p.e>e0,'dash effort recorded');assert(score(p)<p.k-1.6*p.a[0]**2,'dash lowers score')}
// a family word can be probed without touching the world
{const before=pack();const w=probe(s.p[0].a,true);assert(Number.isFinite(w));assert.equal(pack(),before)}
// corrupted or wrong imports are rejected and leave the world untouched
{const before=pack(),bad=[];
 bad.push('nope','{"s":{},"H":[]}',JSON.stringify({s:{...s,p:s.p.slice(1)},H:[]}),JSON.stringify({s,H:Array(121).fill(H[0])}))
 const cp=()=>JSON.parse(JSON.stringify(s));
 {let z=cp();delete z.notes;bad.push(JSON.stringify({s:z,H:[]}))}
 {let z=cp();z.p[4].a=z.p[4].a.slice(0,50);bad.push(JSON.stringify({s:z,H:[]}))}
 {let z=cp();z.p[4].a[9]='x';bad.push(JSON.stringify({s:z,H:[]}))}
 {let z=cp();z.notes=[{}];bad.push(JSON.stringify({s:z,H:[]}))}
 {let z=cp();z.w='Mars';bad.push(JSON.stringify({s:z,H:[]}))}
 {let z=cp();z.t=600;bad.push(JSON.stringify({s:z,H:[]}))}
 bad.push(' '.repeat(6e7+1))
 for(const b of bad)assert.throws(()=>restore(b));assert.equal(pack(),before,'atomic reject')}
// full storage keeps running and says so
{const ls=localStorage;localStorage={setItem(){throw Error('QuotaExceededError')},getItem(){return null}};checkpoint();assert.match($('msg').textContent,/full/);localStorage=ls}
// archive keeps at most 120 snapshots, and its genes are stored compactly
for(let i=0;i<125;i++)next();assert.equal(H.length,120);assert(H.at(-1).p[0].a.every(v=>Math.round(v*1e4)/1e4===v))
// shared meaning is recorded per generation and stays between 0 and 1
assert(H.every(z=>z.c.length===4));for(let i=0;i<300;i++)tick();{const m=meaningOf(s);assert(m>=0&&m<=1)}
// Spanish / English
setLang('es');assert.equal(t('gen'),'Generación');assert.deepEqual(noteParts('G3 · @world|Two islands|90|12'),['G3','Dos islas, 90 luces, 12 % de mutación']);draw()
setLang('en');assert.equal(t('gen'),'Generation');assert.deepEqual(noteParts('G4 · Scattered, 90 lights, 12% mutation'),['G4','Scattered, 90 lights, 12% mutation'],'original notes show as written')
// notes from a file are shown as text, never as markup
s.notes.unshift('G9 · <img src=x onerror=alert(1)>');lastUI=0;draw();assert.match($('notes').innerHTML,/&lt;img/);assert.doesNotMatch($('notes').innerHTML,/<img/)
// UI paths: modes, history, spotlight, tap, brain, chart, sound toggle without audio support
setMode('paused');assert.equal(run,false);setMode('history');assert.equal(view,H.length-1);draw();setMode('live');assert(run);assert.equal(view,-1)
tap(s.p[5].x,s.p[5].y);assert.equal(pick,5)
{let w=null;for(let gx=10;gx<900&&!w;gx+=20)for(let gy=10;gy<600&&!w;gy+=20)if(s.p.every(p=>Math.hypot(p.x-gx,p.y-gy)>40))w=[gx,gy];const lx=s.l[0].x;tap(w[0],w[1]);assert.equal(pick,-1);assert.notEqual(s.l[0].x,lx,'tap on water moves lights')}
famFocus=s.p[0].f;draw();dirty=true;graph();famFocus=-1
$('sound').onclick();assert.equal(A.on,false,'no audio support: stays silent, no crash')
// ---- play: your hand, names, breakthroughs, missions
// a swimmer next to your call hears it as a cyan companion; the call fades after 120 ticks
{const p=s.p[10];for(const q of s.p)if(q!==p&&Math.hypot(wrap(q.x-p.x,900),wrap(q.y-p.y,600))<10)q.x=(q.x+300)%900;s.hand={x:(p.x+4)%900,y:p.y,k:tickNo(s),v:1}
 load(s);HAND=handOf(s);sense(p,10,s);assert.equal(NB,-2,'hand is the nearest voice');assert.equal(IN[7],1,'hears your call');s.hand={x:1,y:1,k:tickNo(s)-120,v:1};assert.equal(handOf(s),null);s.hand=null;HAND=null}
// food you drop is remembered by the swimmer that eats it
{const p=s.p[11],f0=s.fed,d0=p.fd||0;s.l[0]={x:p.x,y:p.y,u:1};tick();assert(p.fd>=d0+1&&s.fed>=f0+1,'fed by you')}
// names pass to children with a numeral
{for(const p of s.p){p.n='Nova';p.nv=1}next();assert(s.p.every(p=>p.n==='Nova'&&p.nv===2));assert.equal(dispName(s.p[0]),'Nova II');assert.equal(roman(14),'XIV')}
// breakthroughs unlock at the end of a generation and queue their announcement
{btQ.length=0;for(const p of s.p)p.k=25;const g=s.g;next();assert(s.bt.haul3===g&&s.bt.haul10===g&&s.bt.haul20===g,'haul breakthroughs');assert(s.bt.legacy!=null,'named lineage of 160');assert(btQ.length>=3);btOn=false;showBt();assert.match($('bt').innerHTML,/BREAKTHROUGH/)}
{const d=pack();restore(d);assert.equal(pack(),d,'breakthroughs and names survive a round trip')}
// calling with no food: if they gather, They Answered unlocks
{tapMode='call';const w=[450,300];for(const p of s.p)if(Math.hypot(p.x-450,p.y-300)<130){p.x=(p.x+450)%900;p.y=(p.y+300)%600}
tap(w[0],w[1]);assert(ans&&ans.n0===0);for(let i=0;i<20;i++){s.p[i].x=w[0]+i;s.p[i].y=w[1]}ans.k-=100;checkAnswer();assert(s.bt.answer!=null,'they answered');tapMode='feed'}
// missions: your world goes home, the mission runs in a fresh tank, and home comes back unchanged
{const store=new Map();localStorage={getItem:k=>store.has(k)?store.get(k):null,setItem:(k,v)=>store.set(k,String(v)),removeItem:k=>store.delete(k)}
 const before=JSON.stringify(s.p.map(p=>p.a)),g0=s.g;startMission('feed');assert.equal(s.ms.id,'feed');assert.equal(s.g,1);assert(store.has('epsilonGenesisHome'))
 for(const p of s.p)p.k=9;next();assert.equal(s.ms.done,3,'three stars when finished fast');assert.equal(JSON.parse(store.get('genesisStars')).feed,3);playUI()
 startMission('famine');s.ms.g0=s.g-29;for(const p of s.p)p.k=0;next();assert.equal(s.ms.fail,1,'out of time')
 goHome();assert.equal(s.g,g0);assert.equal(JSON.stringify(s.p.map(p=>p.a)),before,'home world restored exactly');assert(!store.has('epsilonGenesisHome'));localStorage={}}
// imports with a bad name or mission are refused
{let z=JSON.parse(JSON.stringify(s));z.p[0].n='x'.repeat(30);assert.throws(()=>restore(JSON.stringify({s:z,H:[]})));z=JSON.parse(JSON.stringify(s));z.ms={id:5};assert.throws(()=>restore(JSON.stringify({s:z,H:[]})))}
setLang('es');lastUI=0;btKey=msKey='';draw();setLang('en')
// ---- Genesis 4: growing brains, two parents, species, lifetime learning, water, hall of fame, information
{fresh4(160);s.m=15;assert.equal(s.v,4);assert.equal(s.p.length,160);assert(s.sp.length>=1)
 for(let i=0;i<600*3;i++)tick();assert.equal(s.g,4);assert.equal(H.length,3);assert(H[0].p[0].g===undefined&&H[0].p[0].t.length===5,'snapshots are slim')
 assert(s.p.every(p=>p.g.c.every((c,i,a)=>!i||a[i-1][0]<c[0])),'connections sorted by innovation');assert(s.p.every(p=>s.sp.some(z=>z.id===p.sp)),'every swimmer has a species')
 assert(Object.keys(s.me).length>=5,'hall of fame filled');let flow=0;for(let k=0;k<FCN;k++)flow=Math.max(flow,Math.abs(FU[k])+Math.abs(FV[k]));assert(flow>.01,'the water moves')
 // a reward strengthens recently active connections (lifetime learning), and a probe changes nothing
 {let p=s.p[0];p.g.t[2]=1;STATE.delete(p);p.L=p.g.c.map(()=>0);for(let i=0;i<5;i++){IN.fill(.5);think4(p,true)}reward(p,1);assert(p.L.some(v=>v!==0),'learned');const d=JSON.stringify(p);probe4(p,true);assert.equal(JSON.stringify(p),d)}
 // crossover keeps innovations aligned; compatibility is zero for a genome with itself
 {let A=s.p[1],B=s.p[2],c=cross(A,B);assert(c.c.every(x=>A.g.c.some(y=>y[0]===x[0])),'child genes come from the fitter parent');assert.equal(compat(A.g,A.g),0)}
 // mutation grows brains: force structural mutations
 {let g=JSON.parse(JSON.stringify(s.p[3].g)),n0=hidden(g);const m0=s.m;s.m=100;for(let i=0;i<30;i++)mutate4(g);s.m=m0;assert(hidden(g)>n0,'neurons grew');assert(g.c.length<=260)}
 // zero mutation: genes copy exactly (crossover only mixes existing genes)
 {s.m=0;const set=new Set(s.p.flatMap(p=>p.g.c.map(c=>c.slice(0,4).join())));next4();assert(s.p.every(p=>p.g.c.every(c=>set.has(c.slice(0,4).join()))),'no new genes or weights at 0%');s.m=15}
 // information in bits: none for independent counts, one bit for a perfect code
 assert.equal(bits([10,10,10,10,10,10]),0);assert(Math.abs(bits([50,0,0,0,0,50])-1)<1e-9)
 // round trip, slim history, and atomic rejection of broken Genesis 4 files
 {const d=pack();restore(d);assert.equal(pack(),d,'Genesis 4 round trip');const before=pack(),bad=[];const cp=()=>JSON.parse(d)
  {let b=cp();b.s.p[0].g.c[0][2]=3;bad.push(b)}{let b=cp();b.s.p[0].sp=99999;bad.push(b)}{let b=cp();b.s.p.pop();bad.push(b)}{let b=cp();b.s.nid=1e9;bad.push(b)}{let b=cp();b.s.fl={u:[1],v:[1]};bad.push(b)}{let b=cp();b.s.sp[0].name='x'.repeat(40);bad.push(b)}{let b=cp();b.H[0].p[0].t=[1];bad.push(b)}
  for(const b of bad)assert.throws(()=>restore(JSON.stringify(b)));assert.equal(pack(),before,'atomic reject')}
 // revive a hall-of-fame champion into the tank
 {const k=Object.keys(s.me)[0],n0=s.p.length;revive(+k);assert.equal(s.p.length,n0);assert(s.p.some(p=>JSON.stringify(p.g)===JSON.stringify(s.me[k].gn)),'champion is back')}
 // 1000 swimmers use the spatial hash and give the same nearest light as a full scan
 {fresh4(1000);for(let i=0;i<5;i++)tick();load(s);let ok=0;for(let i=0;i<200;i++){let p=s.p[i];useGrid=false;sense(p,i,s);let a=[TB,TBEST,NB];gridFish(N);gridLights();useGrid=true;sense(p,i,s);useGrid=false;if(a[0]===TB&&a[1]===TBEST&&a[2]===NB)ok++}assert.equal(ok,200,'grid = full scan')}
 lastUI=0;btKey=msKey=treeKey=hofKey='';draw();graph();treeDraw();hofUI();setLang('es');draw();setLang('en')
 // the new breakthroughs read Genesis 4 snapshots
 {s.sp.push({id:999,par:0,g0:1,g1:5});let z={v:4,g:12,p:[{sp:1,hn:5},{sp:2,hn:0}],lm:.5,dl:[1,1]};for(const id of['species','brain5','learner','dialects'])assert(BT.find(b=>b[0]===id)[2](z),id)}
 fresh()}
// ---- frontier: imagination, the Rosetta translator, nature adapts, legendary breakthroughs
{fresh4(160);assert.equal(s.p[0].g.t.length,5,'curiosity and imagination genes')
 // a world model learns: a swimmer whose food senses follow a fixed rule gets less surprised over time
 {let p=s.p[0];p.g.t[4]=1;p.g.t[3]=0;PR.delete(p);p.W=null;TB=0;let early=0,late=0;for(let i=0;i<4000;i++){let ph=i*.05;IN.fill(0);IN[0]=Math.sin(ph);IN[1]=Math.cos(ph);IN[2]=.5;IN[3]=Math.sin(ph-.05);imagine(p);let S=PR.get(p);O_T=0;O_D=0;imagine2(p);if(i>50&&i<150)early+=p.sv;if(i>3800)late+=p.sv}
  assert(late/199<early/99,'surprise falls as the model learns')}
 // the translator finds the context a signal goes with, and refuses thin evidence
 {let r={n:[400,400,400],t:[120,0,0,0,0,0,0,0,0,0],c:[[0,0,0,0,0,0,0,0,0,0],[0,0,0,0,0,0,0,0,0,0],[120,0,0,0,0,0,0,0,0,0]]};let d=decode(r,2);assert(d&&d.j===0&&d.lift>2.9,'cyan means food close');assert.equal(decode(r,0),null);
  assert.equal(decode({n:[10,10,10],t:r.t,c:r.c},2),null,'too little evidence')}
 // contexts are counted from the senses
 {s.rs={};TB=3;NB=-2;IN.fill(0);IN[0]=.9;IN[1]=.9;IN[2]=.9;O_D=0;rsCount(2,s.p[0]);let r=s.rs['s'+s.p[0].sp];assert.deepEqual([...r.c[2]].map(v=>v>0?1:0),[1,1,0,1,0,1,0,0,0,0])}
 // nature adapts: plenty makes food scarcer, famine brings more
 {s.nat={on:1,run:0,cw:1};s.n=90;nature({g:3,p:s.p.map(()=>({k:20}))});assert.equal(s.n,82);nature({g:4,p:s.p.map(()=>({k:1}))});assert.equal(s.n,92);nature({g:5,p:s.p.map(()=>({k:8}))});assert.equal(s.nat.run,1)}
 // legendary breakthroughs: tiers, the dictionary-based ones, the announcement
 {assert(BT.length>=29);assert.equal(TIER.rosetta,'l');s.rs={};let id=s.p[0].sp;s.rs['s'+id]={n:[800,400,800],t:[0,0,0,0,0,160,0,0,0,0],c:[[0,0,0,0,0,0,0,0,0,0],[0,0,0,0,0,0,0,0,0,0],[0,0,0,0,0,160,0,0,0,0]]};
  for(const p of s.p.slice(0,10))p.sp=id;assert(dict().length>=1);assert(BT.find(b=>b[0]==='keeper')[2]({v:4,p:s.p,g:5}),'keeper');spOf(id).g0=s.g-12;s.rs['s'+id].c[2][5]=0;s.rs['s'+id].t[5]=0;s.rs['s'+id].t[0]=160;s.rs['s'+id].c[2][0]=160;assert(BT.find(b=>b[0]==='rosetta')[2]({v:4,p:s.p,g:5}),'rosetta needs an old species')
  btQ.length=0;btOn=false;delete s.bt.rosetta;unlock('rosetta',5);showBt();assert.match($('bt').innerHTML,/LEGENDARY/);assert.equal($('bt').className,'bt leg')}
 // save round trip with translator counts, imagination weights and nature
 {for(let i=0;i<700;i++)tick();const d=pack();restore(d);assert.equal(pack(),d,'round trip');let b=JSON.parse(d);b.s.rs={x:{n:[1],t:[],c:[]}};assert.throws(()=>restore(JSON.stringify(b)));b=JSON.parse(d);b.s.p[0].W=[1,2];assert.throws(()=>restore(JSON.stringify(b)))}
 lastUI=0;btKey=msKey=treeKey=hofKey=wordsKey='';draw();setLang('es');draw();setLang('en');fresh()}
console.log('PASS: classic engine (identical to the original), Genesis 4 engine, saves, languages and UI paths with a stubbed DOM. Real browser checks still required.')
`,C)

// Field station regression checks.
{
 const ctx=page(src);
 vm.runInContext(`fieldUI();
 const seedBefore=__seed;
 const seq=fieldScore(Array(70).fill(s)),bytes=fieldMidi(seq);
 assert.equal(seq.length,64);
 assert.equal(bytes[12]*256+bytes[13],96);
 assert.equal(bytes[20]*256+bytes[21],bytes.length-22);
 assert.equal(bytes[bytes.length-2],47);
 assert.equal(__seed,seedBefore);
 beginTrial(-1);assert.equal(s.hand.v,-1);
 for(let i=0;i<120;i++)tick();
 assert.equal(results.length,1);assert.equal(results[0].v,-1);
 beginTrial(0);assert.equal(s.hand,null);
 for(let i=0;i<120;i++)tick();
 assert.equal(results.length,2);
 beginTrial(1);s.hand=null;tick();assert.equal(trial,null);assert.equal(results.length,2);
 setLang('es');fieldUI();assert.equal($('fieldTitle').textContent,'ESTACIÓN DE CAMPO');
 cam.z=3;draw();`,ctx);
 console.log('ok   field station, cues, interruption, MIDI, language and zoom');
}
