const fs=require('fs'),vm=require('vm'),assert=require('node:assert/strict')
const src=fs.readFileSync(__dirname+'/index.html','utf8').split('<script>').pop().split('</script>')[0]
// A forgiving stand-in for the DOM and canvas: any property or call returns another stub, numbers read as 0.
function stub(store={}){const f=function(){};return new Proxy(f,{get(t,k){if(k===Symbol.toPrimitive)return()=>0;if(k==='then')return undefined;if(k===Symbol.iterator)return undefined;if(k in store)return store[k];return store[k]=stub()},set(t,k,v){store[k]=v;return true},apply(){return stub()},construct(){return stub()}})}
const elements={},noop=()=>{}
const document={getElementById:id=>elements[id]??=stub(),createElement:()=>stub(),querySelectorAll:()=>[]}
vm.runInNewContext(src+`
// --- original baseline checks
assert.equal(s.p.length,160)
assert.equal(wrap(896,900),-4)
s.m=0
const genes=new Set(s.p.map(p=>JSON.stringify(p.a)))
$('step').onclick()
assert.equal(run,false)
assert.equal(s.g,2)
assert.equal(H[0].t,600)
assert(s.p.every(p=>genes.has(JSON.stringify(p.a))),'zero mutation copies genes exactly')
const data=pack()
restore(data)
assert.equal(pack(),data)
assert.throws(()=>restore('{}'))
$('play').onclick()
assert(run)
tick()
assert.equal(s.t,1)
draw()
// --- release-gate checks
// collection: a light placed on a swimmer is collected on the next tick and replaced
{const p=s.p[0],k0=p.k;s.l[0]={x:p.x,y:p.y};tick();assert.equal(p.k,k0+1,'collection');assert.equal(s.l.length,s.n)}
// wrapped sensing uses the shortest displacement across the edge
assert.equal(wrap(-890,900),10);assert.equal(wrap(590,600),-10)
// corrupted imports are rejected and leave the world untouched
{const before=pack();for(const bad of ['nope','{"s":{},"H":[]}',JSON.stringify({s:{...s,p:s.p.slice(1)},H:[]}),JSON.stringify({s,H:Array(121).fill(H[0])})])assert.throws(()=>restore(bad));assert.equal(pack(),before,'atomic reject')}
// archive keeps at most 120 snapshots
for(let i=0;i<125;i++)next();assert.equal(H.length,120)
// a baseline-format save (no extra fields) restores and round-trips
{const legacy=JSON.stringify({s:JSON.parse(JSON.stringify(s)),H:H.slice(-3)});restore(legacy);assert.equal(pack(),legacy)}
// new UI paths run without errors: modes, history, spotlight, tap, brain, chart
setMode('paused');assert.equal(run,false);setMode('history');assert.equal(view,H.length-1);setMode('live');assert(run);assert.equal(view,-1)
tap(s.p[5].x,s.p[5].y);assert.equal(pick,5)
{let w=null;for(let gx=10;gx<900&&!w;gx+=20)for(let gy=10;gy<600&&!w;gy+=20)if(s.p.every(p=>Math.hypot(p.x-gx,p.y-gy)>40))w=[gx,gy];const lx=s.l[0].x;tap(w[0],w[1]);assert.equal(pick,-1);assert.notEqual(s.l[0].x,lx,'tap on water moves lights')}
famFocus=s.p[0].f;draw();dirty=true;graph();famFocus=-1
console.log('PASS: engine, saves and UI paths with a stubbed DOM. Real browser checks still required.')
`,{assert,performance,document,localStorage:{},addEventListener:noop,setInterval:noop,clearInterval:noop,setTimeout:noop,clearTimeout:noop,requestAnimationFrame:noop,confirm:()=>true,alert:noop,console,URL,Blob})
