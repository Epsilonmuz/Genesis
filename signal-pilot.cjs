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
// Instrument a temporary copy only. Preserve neighbor position, distance and bearing.
const hook='imagine(p);think4(p,true);'
assert.equal(src.split(hook).length,2)
const instrumented=src.replace(hook,`
 if(NB>=0){
  const signal=IN[7];
  think4(p,false);const turn=O_T;
  IN[7]=0;think4(p,false);
  exposures++;delta+=Math.abs(turn-O_T);
  if(!mute)IN[7]=signal;
 }
 `+hook)
function run(seed,mute){
 return vm.runInContext(`
  __seed=${seed};fresh4(40);sync();
  let exposures=0,delta=0,mute=${mute};
  for(let t=0;t<120;t++)tick();
  [s.p.reduce((a,p)=>a+p.k,0),exposures,delta/Math.max(1,exposures)]
 `,page(instrumented))
}
console.log('seed,normal_catches,muted_catches,normal_exposures,mean_absolute_turn_change')
for(let seed=1;seed<=12;seed++){
 const [a,n,d]=run(seed,false),[b]=run(seed,true)
 console.log([seed,a,b,n,d].join(','))
}
