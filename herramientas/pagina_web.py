#!/usr/bin/env python3
"""Deja index.html de la web con los dos paquetes del juego: el estable (el de todos) y el de pruebas (versión beta).
Uso: pagina_web.py <index.html> <juego-estable-X.pck> <juego-pruebas-Y.pck>   (los dos ficheros, en la misma carpeta)
La página arranca el estable salvo que el navegador tenga la clave «pkh_canal» = «pruebas» (la pone el propio juego
cuando el servidor dice que la cuenta es probadora) o «adelantado» (la pone el interruptor del acceso adelantado, solo
en las partidas que el servidor marca). Vale tanto para una página recién exportada como para una ya puesta."""
import os, re, sys

def poner(html, estable, pruebas):
    carpeta = os.path.dirname(os.path.abspath(html))
    s = open(html, encoding='utf-8').read()
    m = re.search(r'const GODOT_CONFIG = (\{.*?\});', s)
    assert m, 'no encuentro GODOT_CONFIG'
    import json
    c = json.loads(m.group(1))
    wasm = c['fileSizes']['index.wasm']
    c['fileSizes'] = {estable: os.path.getsize(os.path.join(carpeta, estable)),
                      pruebas: os.path.getsize(os.path.join(carpeta, pruebas)), 'index.wasm': wasm}
    c.pop('mainPack', None)
    cuerpo = json.dumps(c, separators=(',', ':'), ensure_ascii=False)
    nuevo = 'const GODOT_CONFIG = {"mainPack":"%s",%s;' % (estable, cuerpo[1:])
    s = s[:m.start()] + nuevo + s[m.end():]
    # La elección del paquete, antes de arrancar el motor.
    s = re.sub(r'\n// pkh_canal:[^\n]*', '', s)
    s = re.sub(r'\ntry \{[^\n]*pkh_canal[^\n]*', '', s)   # la elección de una pasada anterior (página ya puesta)
    eleccion = '\n// pkh_canal: la cuenta probadora y la de acceso adelantado ven la versión beta\ntry { var pkhCanal = localStorage.getItem("pkh_canal"); if (pkhCanal === "pruebas" || pkhCanal === "adelantado") { GODOT_CONFIG.mainPack = "%s"; } } catch (e) {}\n' % pruebas
    i = s.index(nuevo) + len(nuevo)
    s = s[:i] + eleccion + s[i:]
    if 'manifest.webmanifest' not in s:
        cabecera = '''<link rel="manifest" href="manifest.webmanifest">
<meta name="theme-color" content="#1f4a2c">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-title" content="Pokehispania">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
'''
        s = s.replace('<title>', cabecera + '<title>', 1)
        s = s.replace('href="index.apple-touch-icon.png"', 'href="icono-180.png"').replace('href="index.icon.png"', 'href="icono-192.png"')
    assert '"mainPack":"%s"' % estable in s and pruebas in s and 'pkh_canal' in s and 'manifest.webmanifest' in s
    open(html, 'w', encoding='utf-8').write(s)

if __name__ == '__main__':
    poner(sys.argv[1], sys.argv[2], sys.argv[3])
