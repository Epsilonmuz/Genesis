// Real-browser checks for Genesis (headless Chrome over the DevTools protocol).
// Usage: node .github/scripts/browser-check.mjs http://127.0.0.1:8080/ [outdir]
import { spawn } from 'node:child_process';
import { writeFileSync, mkdirSync } from 'node:fs';
const url = process.argv[2] || 'http://127.0.0.1:8080/', out = process.argv[3] || 'shots';
mkdirSync(out, { recursive: true });
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const chrome = spawn(process.env.CHROME || 'google-chrome', ['--headless=new', '--no-sandbox', '--disable-gpu', '--autoplay-policy=no-user-gesture-required', '--hide-scrollbars', '--remote-debugging-port=9555', '--user-data-dir=/tmp/genesis-chrome', 'about:blank'], { stdio: 'ignore' });
let ws; for (let i = 0; i < 60; i++) { try { const l = await (await fetch('http://127.0.0.1:9555/json')).json(); const p = l.find((x) => x.type === 'page'); if (p) { ws = new WebSocket(p.webSocketDebuggerUrl); break; } } catch {} await sleep(500); }
await new Promise((r) => ws.addEventListener('open', r));
let id = 0; const pend = new Map(), errors = [];
ws.addEventListener('message', (m) => { const d = JSON.parse(m.data); if (d.id && pend.has(d.id)) { pend.get(d.id)(d); pend.delete(d.id); }
  if (d.method === 'Runtime.exceptionThrown') errors.push(d.params.exceptionDetails.exception?.description || d.params.exceptionDetails.text);
  if (d.method === 'Runtime.consoleAPICalled' && d.params.type === 'error') errors.push(d.params.args.map((a) => a.value).join(' ')); });
const cmd = (method, params = {}) => new Promise((r) => { const i = ++id; pend.set(i, r); ws.send(JSON.stringify({ id: i, method, params })); });
const js = async (e) => (await cmd('Runtime.evaluate', { expression: e, awaitPromise: true, returnByValue: true })).result?.result?.value;
let pass = 0, fail = 0; const check = (ok, name, info = '') => { console.log(`  ${ok ? 'ok  ' : 'FAIL'} ${name}${info ? '  ' + info : ''}`); ok ? pass++ : fail++; };
async function open(w, h) { await cmd('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: w < 500 ? 3 : 1, mobile: w < 500 }); await cmd('Page.navigate', { url }); await sleep(2500); }
async function shot(name, full = false) { const r = await cmd('Page.captureScreenshot', { format: 'png', captureBeyondViewport: full }); writeFileSync(`${out}/${name}.png`, Buffer.from(r.result.data, 'base64')); }
await cmd('Runtime.enable'); await cmd('Page.enable');
// clean storage so the check starts from a fresh world
await cmd('Page.navigate', { url }); await sleep(800); await js('localStorage.clear()');
await open(1280, 900);
const t0 = await js('({g:s.g,t:s.t,frames})'); await sleep(2000); const t1 = await js('({g:s.g,t:s.t,frames,canvas:[$("sea").width,$("sea").height]})');
check(t1.frames > 20, 'frames are being drawn', JSON.stringify(t1));
check(t1.t !== t0.t || t1.g !== t0.g, 'cycle changes within 2 s');
check((await js('document.getElementById("boot").hidden')) === true, 'no error panel on a healthy start');
await js('$("play").onclick()'); const pa = await js('({g:s.g,t:s.t})'); await sleep(1200); const pb = await js('({g:s.g,t:s.t,run})');
check(pa.t === pb.t && pa.g === pb.g && pb.run === false, 'pause holds the world still');
await js('$("step").onclick()'); const st = await js('({g:s.g,t:s.t,run,H:H.length})');
check(st.g === pa.g + 1 && st.t === 0 && st.run === false, 'Next generation steps exactly one generation and pauses', JSON.stringify(st));
await js('$("play").onclick()'); await sleep(800); check(await js('run && s.t>0'), 'resume continues');
// tap selection through real pointer events
const sel = await js(`(()=>{const c=$('sea'),r=c.getBoundingClientRect(),p=s.p[7];run=false;cam.z=1;cam.x=450;cam.y=300;const x=r.left+p.x/900*r.width,y=r.top+p.y/600*r.height;
  for(const t of ['pointerdown','pointerup'])c.dispatchEvent(new PointerEvent(t,{clientX:x,clientY:y,pointerId:1,bubbles:true}));return pick})()`);
check(sel === 7, 'tapping a swimmer selects it', 'pick=' + sel);
const drop = await js(`(()=>{const c=$('sea'),r=c.getBoundingClientRect();pick=-1;let x=r.left+5,y=r.top+5;const n0=s.notes.length,l0=JSON.stringify(s.l[0]);
  for(const t of ['pointerdown','pointerup'])c.dispatchEvent(new PointerEvent(t,{clientX:x,clientY:y,pointerId:2,bubbles:true}));return {moved:JSON.stringify(s.l[0])!==l0||pick>=0}})()`);
check(drop.moved, 'tapping water drops lights (or picks a swimmer there)');
const zm = await js(`(()=>{const c=$('sea'),r=c.getBoundingClientRect();c.dispatchEvent(new WheelEvent('wheel',{clientX:r.left+r.width/2,clientY:r.top+r.height/2,deltaY:-400,bubbles:true,cancelable:true}));return cam.z})()`);
check(zm > 1.5, 'wheel zoom', 'z=' + zm.toFixed(2));
await js('cam.z=1;camClamp();pick=7;run=true'); await sleep(600);
await js('for(let i=0;i<6;i++)$("step").onclick();setMode("live")'); await sleep(1500);
const hist = await js(`(()=>{const c=$('plot'),r=c.getBoundingClientRect();graph();const p=plotPts[2];c.dispatchEvent(new MouseEvent('click',{clientX:r.left+p.x/900*r.width,clientY:r.top+p.y/230*r.height,bubbles:true}));return {view,run,g:current().g}})()`);
check(hist.view === 2 && hist.run === false, 'clicking the chart opens that snapshot', JSON.stringify(hist));
await shot('v2_desktop_history'); await js('setMode("live");pick=7;cam.follow=false'); await sleep(1200); await shot('v2_desktop');
await js('pick=7;$("follow").onclick()'); await sleep(1800); await shot('v2_desktop_follow'); await js('cam.follow=false;cam.z=1;camClamp()');
// keyboard
await js(`dispatchEvent(new KeyboardEvent('keydown',{key:' '}))`); check((await js('run')) === false, 'Space pauses'); await js(`dispatchEvent(new KeyboardEvent('keydown',{key:' '}))`); check(await js('run'), 'Space resumes');
// talking brains, sound and language switch
const br = await js(`(()=>({v:s.v,conns:s.p[0].g.c.length,species:s.sp.length,brainW:$('brain').width,flow:FU.some(v=>v!==0)}))()`);
check(br.v === 4 && br.conns > 0 && br.brainW > 0 && br.flow, 'a new world runs Genesis 4: grown brain, species, moving water', JSON.stringify(br));
await js('$("sound").onclick()'); await sleep(400); const au = await js('({on:A.on,state:A.c&&A.c.state})');
check(au.on && au.state === 'running', 'sound starts on tap', JSON.stringify(au)); await js('$("sound").onclick()');
await js('setLang("es")'); await sleep(300); const es = await js('({step:$("step").textContent,title:document.querySelector("[data-t=langT]").textContent,lang:document.documentElement.lang})');
check(es.step === 'Siguiente generación' && es.title === 'LENGUAJE' && es.lang === 'es', 'Spanish switch', JSON.stringify(es));
await shot('v2_desktop_es'); await js('setLang("en")');
// an original-format save in this browser is upgraded and its original copy is left alone
const mig = await js(`(()=>{fresh();const z=JSON.parse(JSON.stringify(s));for(const p of z.p){p.a=p.a.slice(0,27);delete p.o;delete p.e;delete p.h}delete z.c;delete z.v;const legacy=JSON.stringify({s:z,H:[]});removeEventListener('pagehide',checkpoint);localStorage.removeItem('epsilonGenesis02');localStorage.setItem('epsilonGenesis01',legacy);return legacy.length})()`);
await cmd('Page.reload'); await sleep(2500);
const mg = await js(`({genes:s.p[0].a.length,zeros:upgradedAtBoot,old:JSON.parse(localStorage.getItem('epsilonGenesis01')).s.p[0].a.length,frames})`);
check(mg.genes === 83 && mg.zeros && mg.old === 27 && mg.frames > 20, 'original save upgraded at startup, original copy untouched', JSON.stringify(mg));
await js('checkpoint()');
// play: name a swimmer, breakthrough announcement, call mode, missions and home
const nm = await js(`(()=>{setMode('live');pick=3;$('nameBtn').onclick();$('nameIn').value='Nova';$('nameBox').requestSubmit();return {n:s.p[3].n,hidden:$('nameBox').hidden}})()`);
check(nm.n === 'Nova' && nm.hidden, 'naming a swimmer', JSON.stringify(nm));
await js('scrollTo(0,0);pick=3;cam.z=3;cam.x=s.p[3].x;cam.y=s.p[3].y;camClamp();run=false;pause(true)'); await sleep(700); await shot('v3_named'); await js('cam.z=1;camClamp();pause(false)');
await js('scrollTo(0,0)');await js(`delete s.bt.word25;unlock('word25',s.g)`); await sleep(1400);
const bo = await js(`({vis:!$('bt').hidden,cls:$('bt').className,txt:$('bt').textContent})`);
check(bo.vis && /show/.test(bo.cls) && /First Word/.test(bo.txt), 'breakthrough announcement appears', bo.txt.slice(0, 40)); await shot('v3_breakthrough');
await js(`$('bt').click()`); await sleep(700); check(await js(`$('bt').hidden`), 'tapping the announcement closes it');
const cl = await js(`(()=>{qa('#tapSeg button')[1].click();const c=$('sea'),r=c.getBoundingClientRect();for(const t of ['pointerdown','pointerup'])c.dispatchEvent(new PointerEvent(t,{clientX:r.left+r.width*.5,clientY:r.top+r.height*.5,pointerId:5,bubbles:true}));const out={mode:tapMode,ans:!!ans||pick>=0,hand:!!s.hand};qa('#tapSeg button')[0].click();return out})()`);
check(cl.mode === 'call' && cl.ans, 'call mode starts a call', JSON.stringify(cl));
const g0 = await js('s.g');
const ms1 = await js(`(()=>{const b=document.querySelector('#msList button[data-ms=talk]');b.click();return {armed:msArm,g:s.g}})()`);
await sleep(300);
const ms2 = await js(`(()=>{document.querySelector('#msList button[data-ms=talk]').click();return {id:s.ms&&s.ms.id,g:s.g,home:!!localStorage.getItem('epsilonGenesisHome')}})()`);
check(ms1.armed === 'talk' && ms1.g === g0 && ms2.id === 'talk' && ms2.g === 1 && ms2.home, 'mission needs two taps, then your world goes home', JSON.stringify([ms1, ms2]));
await sleep(1200); await js(`document.getElementById('msCard').scrollIntoView()`); await sleep(500); await shot('v3_missions'); await js('scrollTo(0,0)');
await js(`document.getElementById('homeBtn').click()`); await sleep(400);
check((await js('({g:s.g,ms:!!s.ms})')).g >= g0 && !(await js('!!s.ms')), 'Return home restores your world');
await js(`document.getElementById('btCard').scrollIntoView()`); await sleep(400); await shot('v3_badges'); await js('scrollTo(0,0)');
// Genesis 4 panels and a 400-swimmer world
await js(`$('reset').onclick();$('reset').onclick()`); await sleep(500);
for (let i = 0; i < 6; i++) await js('$("step").onclick()'); await js('setMode("live")'); await sleep(800);
const g4 = await js(`(()=>{treeKey='';hofKey='';lastUI=0;draw();return {v:s.v,rows:treeRows.length,hof:document.querySelectorAll('#hof button').length,filled:Object.keys(s.me||{}).length,bits:$('infoBits').textContent}})()`);
check(g4.v === 4 && g4.rows >= 1 && g4.hof === 36 && g4.filled > 0, 'tree of life and hall of fame draw', JSON.stringify(g4));
const rv = await js(`(()=>{const k=+Object.keys(s.me)[0];hofSel=k;hofKey='';hofUI();document.getElementById('revive').click();return s.v===4&&pick>=0&&!!s.me[k].gn&&JSON.stringify(s.p[pick].g)===JSON.stringify(s.me[k].gn)})()`);
check(rv, 'Revive puts a hall-of-fame champion back in the tank');
await js('btQ.length=0;hideBt()'); await sleep(500); await js(`document.getElementById('treeCard').scrollIntoView()`); await sleep(500); await shot('v4_tree'); await js(`document.getElementById('hofCard').scrollIntoView()`); await sleep(400); await shot('v4_hof'); await js('scrollTo(0,0)');
await js(`document.querySelector('#popSeg button[data-n="400"]').click();$('reset').onclick();$('reset').onclick()`); await sleep(3000);
const big = await js(`({n:s.p.length,tps:Math.round(tps),frames})`);
check(big.n === 400 && big.tps > 30, '400 swimmers run', JSON.stringify(big)); await js('pick=-1;cam.z=1;camClamp();btQ.length=0;hideBt()'); await sleep(900); await shot('v4_400');
await js(`document.querySelector('#popSeg button[data-n="160"]').click();$('reset').onclick();$('reset').onclick()`); await sleep(1500);
await js(`for(let i=0;i<8;i++)$('step').onclick();setMode('live');pick=0;cam.z=2.4;cam.follow=true`); await sleep(900); await js('btQ.length=0;hideBt()'); await sleep(1200); await shot('v4_zoom'); await js('cam.follow=false'); await js('cam.z=1;camClamp()');
// frontier: evolve a real world, then read what the translator decoded
await js(`document.querySelector('#popSeg button[data-n="160"]').click();$('reset').onclick();$('reset').onclick();s.m=15`);
for (let i = 0; i < 6; i++) await js('for(let k=0;k<5;k++)$("step").onclick()');
const fr = await js(`(()=>{const d=dict(),W=tr('words');return {g:s.g,words:d.map(x=>[spOf(x.id).name,x.c?W[x.c.j]:'',x.m?W[x.m.j]:'']),sv:H.at(-1).sv,bt:Object.keys(s.bt).length}})()`);
check(fr.g >= 30 && fr.sv > 0 && fr.sv < 1, 'a 30-generation world evolves, with imagination running', JSON.stringify(fr));
console.log('       decoded words:', JSON.stringify(fr.words));
await js(`(()=>{btQ.length=0;hideBt();setMode('live');let best=s.p.findIndex(p=>{let b=(p.o||0)<-1/3?0:(p.o||0)>1/3?2:1;return b!==1&&decode((s.rs||{})['s'+p.sp],b)});pick=best>=0?best:0;cam.z=2.4;cam.follow=true;window.__spk=best})()`);
await sleep(1500); await js('btQ.length=0;hideBt()'); const ph = await js('(time%2.6)'); await sleep(Math.max(0, (1.3 - ph + 2.6) % 2.6) * 1000); await shot('v5_bubbles'); await js('cam.follow=false;cam.z=1;camClamp()');
await js(`document.getElementById('langCard').scrollIntoView()`); await sleep(500); await shot('v5_lang'); await js('scrollTo(0,0)');
await js(`delete s.bt.rosetta;btQ.length=0;btOn=false;unlock('rosetta',s.g)`); await sleep(1600);
check(await js(`$('bt').className==='bt leg show'`), 'legendary breakthroughs get their own announcement'); await shot('v5_legendary'); await js('hideBt()'); await sleep(600);
await js(`document.getElementById('btCard').scrollIntoView()`); await sleep(500); await shot('v5_badges'); await js('scrollTo(0,0)');
const nt = await js(`(()=>{document.querySelector('#natSeg button[data-v="1"]').click();return !!(s.nat&&s.nat.on)})()`); check(nt, 'Nature adapts can be switched on');
const nw = await js(`(()=>{const g0=s.g;$('reset').onclick();const after1=s.g;$('reset').onclick();return {g0,after1,after2:s.g,H:H.length}})()`);
check(nw.after1 === nw.g0 && nw.after2 === 1 && nw.H === 0, 'New world needs a second tap, then starts fresh', JSON.stringify(nw));
for (let i = 0; i < 4; i++) await js('$("step").onclick()'); await js('setMode("live")');
// phone widths (the saved world carries over)
for (const w of [390, 320]) { await open(w, 844); const m = await js('({sw:document.documentElement.scrollWidth,cw:innerWidth,frames})');
  check(m.sw <= m.cw + 1, `no horizontal overflow at ${w}px`, JSON.stringify(m)); check(m.frames > 20, `animates at ${w}px`); await shot(`v2_${w}`); await shot(`v2_${w}_full`, true); }
await js('setLang("es");cam.z=3;draw();$("fieldCard").scrollIntoView()');
check(await js('$("fieldTitle").textContent==="ESTACIÓN DE CAMPO" && fieldMidi(fieldScore([s])).length===41'), 'Field Station Spanish and MIDI');
await shot('field_station_phone');
await js('setLang("en");cam.z=1;window.scrollTo(0,0)');
// rotation
await open(844, 390); check((await js('frames')) > 20, 'landscape phone animates'); await shot('v2_landscape');
await cmd('Emulation.setDeviceMetricsOverride',{width:390,height:844,deviceScaleFactor:2,mobile:true});
await cmd('Page.navigate',{url:new URL('minds.html',url).href});await sleep(1800);
check(await js('Number(document.getElementById("gen").textContent)>0 && document.documentElement.scrollWidth<=innerWidth+1'),'Minds evolves at phone width');
check(await js('document.querySelector("#symbols button").click();document.querySelector("#reply").textContent.includes("→")'),'Human signal reaches receiver');
check(await js('document.querySelector("#next").click();document.querySelector("#task").textContent.includes("Puzzle 2")'),'Puzzle changes');
await shot('minds-phone',true);
check(errors.length === 0, 'no page errors', errors.slice(0, 3).join(' | '));
console.log(`${pass} passed, ${fail} failed`);
ws.close(); chrome.kill(); process.exit(fail ? 1 : 0);
