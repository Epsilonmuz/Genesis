"""Run with Python 3 and Pillow from the repository root."""
from pathlib import Path
from PIL import Image
import json, hashlib, zipfile, subprocess
out=Path('dist')
out.mkdir(exist_ok=True)
web={}
icons=[]
for n in (180,192,512):
 import io
 buf=io.BytesIO()
 Image.open(next(Path('ios').rglob('AppIcon.png'))).resize((n,n)).save(buf,'PNG')
 name=f'icon{n}.png'
 web[name]=buf.getvalue()
 icons.append(dict(src=name,sizes=f'{n}x{n}',type='image/png'))
web['manifest.webmanifest']=json.dumps(dict(name='Genesis · Epsilon',short_name='Genesis',display='standalone',start_url='./index.html',scope='./',background_color='#060d16',theme_color='#060d16',icons=icons)).encode()
web['index.html']=Path('index.html').read_text().replace('<title>',"""<link rel="manifest" href="./manifest.webmanifest"><link rel="apple-touch-icon" href="./icon180.png"><script>
if(location.protocol!=='file:' && 'serviceWorker' in navigator)
 navigator.serviceWorker.register('./sw.js').catch(console.warn)
</script><title>""",1).encode()
web['minds.html']=Path('minds.html').read_bytes()
web['cortex.html']=Path('cortex.html').read_bytes()
web['wilds.html']=Path('wilds.html').read_bytes()
web['expedition.html']=Path('expedition.html').read_bytes()
web['cortex-body.html']=Path('cortex-body.html').read_bytes()
web['index.html']=web['index.html'].replace(b'<header class=top>',b'<a style="display:inline-block;color:#7ee9d1;padding:10px 0;font-weight:bold" href="./expedition.html">Play Storm Relay &#8599;</a> &nbsp; <a style="color:#7ee9d1" href="./wilds.html">Genesis Wilds &#8599;</a> &nbsp; <a style="color:#7ee9d1" href="./cortex-body.html">Cortex Body &#8599;</a> &nbsp; <a style="color:#7ee9d1" href="./cortex.html">Circuit Lab &#8599;</a> &nbsp; <a style="color:#7ee9d1" href="./minds.html">Open Genesis Minds / Laboratorio de inteligencia &#8599;</a><header class=top>',1)
web['words.html']=Path('words.html').read_bytes()
version=hashlib.sha256(b''.join(web.values())).hexdigest()[:16]
web['sw.js']=("""const prefix='genesis:'+self.registration.scope+':',key=prefix+'%s',files=%s;
self.addEventListener('install',e=>e.waitUntil(caches.open(key).then(c=>c.addAll(files))));
self.addEventListener('activate',e=>e.waitUntil(caches.keys().then(keys=>Promise.all(keys.filter(k=>k.startsWith(prefix)&&k!==key).map(k=>caches.delete(k))))));
self.addEventListener('fetch',e=>{
 const url=new URL(e.request.url);
 if(e.request.method!=='GET')return;
 url.search='';
 const path=url.href===self.registration.scope?'index.html':files.find(f=>new URL(f,self.registration.scope).href===url.href);
 if(path)e.respondWith(caches.open(key).then(c=>c.match(path)).then(r=>r||fetch(e.request)));
});
"""%(version,json.dumps(list(web)))).encode()
guide="""GENESIS · EPSILON
Escritorio (Windows, macOS, Linux): extrae el ZIP y abre index.html en Chrome o Edge. En el paquete completo usa Web/index.html.
Móvil y Chromebook: publica el contenido de Web (o del ZIP Web) en una carpeta propia de un servidor HTTPS. Abre esa dirección. En iPhone/iPad usa Safari > Compartir > Añadir a pantalla de inicio. En Android usa Chrome > Instalar aplicación o Añadir a pantalla de inicio. Espera la primera carga, vuelve a abrir y comprueba el modo avión. Las voces dependen del dispositivo.
Exporta tus mundos antes de cambiar de navegador, dirección o dispositivo. Las partidas locales no se sincronizan.
Proyecto nativo para iPhone en el paquete completo: abre Source/ios/Genesis.xcodeproj en Mac, configura la firma y sigue Source/ios/README.md. Swarm requiere esa versión. Manual ilustrado en Source/docs/MANUAL.md.
"""
def pack(name,data):
 with zipfile.ZipFile(out/name,'w',zipfile.ZIP_DEFLATED) as z:
  z.writestr('LEEME.txt',guide)
  for p,b in data.items():z.writestr(p,b)
 with zipfile.ZipFile(out/name) as z:assert z.testzip() is None
pack('Genesis-Web.zip',web)
src={'Source/'+p:Path(p).read_bytes() for p in subprocess.check_output(['git','ls-files','-z']).decode().split(chr(0)) if p}
src['Source/package_genesis.py']=Path(__file__).read_bytes()
pack('Genesis-Completo.zip',dict(src,**{'Web/'+p:b for p,b in web.items()}))
