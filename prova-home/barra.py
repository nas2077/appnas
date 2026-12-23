# Una pagina finta che cambia vestito a comando: serve a vedere come viene l'orologio in alto quando l'app diventa chiara, con un'icona messa prima e una messa dopo.
# http://localhost:8080/ è la pagina, /v/N sceglie il vestito. /resti: una carta storta tolta insieme al suo elenco, in quattro modi, per vedere quando Safari ne lascia una fettina sullo schermo.
import http.server
V = [('black-translucent', '#191630', '#191630', '#fff', 'dark'), ('black-translucent', '#ffffff', '#ffffff', '#000', 'light'), ('default', '#ffffff', '#ffffff', '#000', 'light')]
# le carte se ne vanno una alla volta: quello che cambia nello stesso momento Safari lo ridisegna in un riquadro solo, e un resto si cancellerebbe per caso
RESTI = '''<!doctype html><html lang="it"><meta charset="utf-8"><title>Resti</title><meta name="viewport" content="width=device-width, initial-scale=1"><style>body{margin:12px 16px;background:#fff;color:#000;font:600 16px sans-serif}h3{margin:14px 0;font-size:15px}.p{height:60px}.o{display:grid}.c{height:58px;border-radius:16px;background:#7ae0e0;transform:rotate(-1.1deg)}.ombra{box-shadow:0 0 0 9px #0000}button{position:fixed;left:16px;right:16px;bottom:16px;height:52px;font:700 17px sans-serif;will-change:transform}</style>
<button id="via">Togli le carte</button><h3>A: com'è</h3><div class="p"><div class="o"><div class="c"></div></div></div><h3>B: elenco con un'ombra invisibile</h3><div class="p"><div class="o ombra"><div class="c"></div></div></div><h3>C: prima si raddrizza</h3><div class="p"><div class="o"><div class="c"></div></div></div><h3>D: si raddrizza, ma senza aspettare</h3><div class="p"><div class="o"><div class="c"></div></div></div><h3 id="f">pronte</h3>
<script>via.onclick=()=>{const[a,b,c,d]=document.querySelectorAll('.p'),dritta=x=>x.querySelector('.c').style.transform='none',via=x=>x.innerHTML='<i>tolta</i>';[()=>via(a),()=>via(b),()=>{dritta(c);void c.offsetHeight;via(c)},()=>{dritta(d);via(d)},()=>{f.textContent='carte tolte'}].forEach((x,i)=>setTimeout(x,600+i*600))}</script>'''
# /zoom?v=N, da aprire dall'icona: che cosa ferma i due tocchi in fretta e le due dita. 0 niente, 1 il viewport dice di no, 2 tutta la pagina si può toccare, 3 il secondo tocco si ferma (tempo da dito alzato a dito giù), 4 come 3 ma da alzato ad alzato. La scritta dice la scala e gli ultimi tocchi: g giù, s su, quanti ms dopo quello prima, n se non si poteva fermare, f se fermato.
def zoom(n):
    vp = 'width=device-width, initial-scale=1, viewport-fit=cover' + (', maximum-scale=1, user-scalable=no' if n == 1 else '')
    return f'''<!doctype html><html lang="it"><meta charset="utf-8"><title>Zoom{n}</title><meta name="viewport" content="{vp}"><meta name="apple-mobile-web-app-title" content="Zoom{n}"><meta name="apple-mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<style>html{{background:#fff;color:#000;font:600 17px sans-serif;touch-action:{'auto' if n < 2 else 'pan-x pan-y'}}}body{{margin:0;padding:80px 20px 0}}h1{{font-size:40px;margin:30px 0 20px}}#i{{margin-top:200px;font-size:13px}}</style>
<main><h1>Titolo</h1><p>Un testo lungo abbastanza da stare su due righe piene, come succede nelle scene.</p></main><p id="i">scala 1.00</p>
<script>const v={n};let E=[],su=-1000,giu=0,ora=0;if(v==2)document.querySelector('main').addEventListener('click',()=>{{}});
for(const t of['touchstart','touchend'])addEventListener(t,e=>{{const k=e.timeStamp,d=v==3?giu-su<500:v==4?k-su<500:false;if(t=='touchstart')giu=k;else{{if(d&&e.cancelable)e.preventDefault();su=k}}E.push((t=='touchstart'?'g':'s')+Math.round(k-(ora||k))+(e.cancelable?'':'n')+(e.defaultPrevented?'f':''));ora=k}},{{passive:v<3||t=='touchstart'}});
setInterval(()=>{{i.textContent='scala '+visualViewport.scale.toFixed(2)+', '+E.slice(-4).join(' ')}},300)</script>'''
n = 0
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        global n
        if self.path.startswith('/v/'): n = int(self.path[3:]); b = str(n)
        elif self.path.startswith('/resti'): b = RESTI
        elif self.path.startswith('/zoom'): b = zoom(int(self.path.split('v=')[1][:1]))
        else:
            s, t, f, c, m = V[n]
            b = f'''<!doctype html><html lang="it"><meta charset="utf-8"><title>Barra{n}</title><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover"><meta name="apple-mobile-web-app-title" content="Barra{n}">
<meta name="apple-mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-status-bar-style" content="{s}">{f'<meta name="theme-color" content="{t}">' if t else ''}<meta name="color-scheme" content="{m}">
<style>html{{background:{f};color:{c};font:700 22px sans-serif}}body{{margin:0;padding-top:calc(env(safe-area-inset-top) + 20px)}}p{{margin:8px 20px}}body::before{{content:"";position:fixed;inset:0 0 auto;height:env(safe-area-inset-top);background:{f};z-index:9}}#i{{position:fixed;top:45%;left:0;right:0;margin:0;padding:12px 20px;background:#ff0}}</style><p>scene su {n}</p><p>{s}</p><p>{t} {m}</p><p id="i"></p><div id="q" style="height:env(safe-area-inset-top);width:0;position:absolute"></div>
{''.join(f'<p>{k} WWWWWWWWWWWWWWW</p>' for k in range(60))}<script>setInterval(() => {{ i.textContent = 'sopra ' + q.offsetHeight + ', alta ' + innerHeight + ', scorsa ' + Math.round(scrollY) }}, 300)</script>'''
        b = b.encode(); self.send_response(200); self.send_header('content-type', 'text/html; charset=utf-8'); self.send_header('cache-control', 'no-store'); self.send_header('content-length', str(len(b))); self.end_headers(); self.wfile.write(b)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('', 8080), H).serve_forever()
