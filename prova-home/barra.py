# Una pagina finta che cambia vestito a comando: serve a vedere come viene l'orologio in alto quando l'app diventa chiara, con un'icona messa prima e una messa dopo.
# http://localhost:8080/ è la pagina, /v/N sceglie il vestito.
import http.server
V = [('black-translucent', '#191630', '#191630', '#fff', 'dark'), ('black-translucent', '#ffffff', '#ffffff', '#000', 'light'), ('default', '#ffffff', '#ffffff', '#000', 'light')]
n = 0
class H(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        global n
        if self.path.startswith('/v/'): n = int(self.path[3:]); b = str(n)
        else:
            s, t, f, c, m = V[n]
            b = f'''<!doctype html><html lang="it"><meta charset="utf-8"><title>Barra{n}</title><meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover"><meta name="apple-mobile-web-app-title" content="Barra{n}">
<meta name="apple-mobile-web-app-capable" content="yes"><meta name="apple-mobile-web-app-status-bar-style" content="{s}">{f'<meta name="theme-color" content="{t}">' if t else ''}<meta name="color-scheme" content="{m}">
<style>html{{background:{f};color:{c};font:700 22px sans-serif}}body{{margin:0;padding-top:calc(env(safe-area-inset-top) + 20px)}}p{{margin:8px 20px}}body::before{{content:"";position:fixed;inset:0 0 auto;height:env(safe-area-inset-top);background:{f};z-index:9}}#i{{position:fixed;top:45%;left:0;right:0;margin:0;padding:12px 20px;background:#ff0}}</style><p>scene su {n}</p><p>{s}</p><p>{t} {m}</p><p id="i"></p><div id="q" style="height:env(safe-area-inset-top);width:0;position:absolute"></div>
{''.join(f'<p>{k} WWWWWWWWWWWWWWW</p>' for k in range(60))}<script>setInterval(() => {{ i.textContent = 'sopra ' + q.offsetHeight + ', alta ' + innerHeight + ', scorsa ' + Math.round(scrollY) }}, 300)</script>'''
        b = b.encode(); self.send_response(200); self.send_header('content-type', 'text/html; charset=utf-8'); self.send_header('cache-control', 'no-store'); self.send_header('content-length', str(len(b))); self.end_headers(); self.wfile.write(b)
    def log_message(self, *a): pass
http.server.ThreadingHTTPServer(('', 8080), H).serve_forever()
