#!/usr/bin/env python3
"""Las fichas de las alimañas viven en Drive (Mi unidad/POKEHISPANIA/ALIMANAS), un documento de Word por alimaña,
para poder abrirlas y cambiarlas desde el móvil. Las de Drive mandan; la carpeta ALIMANAS/ del Mac se saca de ellas.

  python3 herramientas/alimanas_drive.py traer      Drive -> comprueba -> ALIMANAS/*.txt y datos/alimanas.csv
  python3 herramientas/alimanas_drive.py comprobar  lo mismo, pero solo dice si están bien; no toca nada
  python3 herramientas/alimanas_drive.py subir      ALIMANAS/*.txt del Mac -> Drive (solo si Drive está vacío, o con --pisar)

Con --drive OTRA_CARPETA se usa otra carpeta en lugar de la de Drive (para pruebas).
Una alimaña que desaparece de Drive no se quita sola: hay que decirlo con --quitar id (y no puede estar en uso).
Si una ficha tiene un fallo, «traer» no aplica nada y dice qué documento y qué línea.
Solo biblioteca estándar (y «sips», que viene con el Mac, para pasar un dibujo PNG a dibujo de texto).
"""
import csv, glob, html, json, os, re, shutil, struct, subprocess, sys, tempfile, unicodedata, zipfile
RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(RAIZ, 'herramientas'))
import alimanas as A

EN_MINUSCULAS = ['id', 'tipo', 'rareza', 'etapa', 'evoluciona_a', 'ataques', 'capturable', 'salvaje']

def carpeta_drive():
    c = glob.glob(os.path.expanduser('~/Library/CloudStorage/GoogleDrive-*/Mi unidad/POKEHISPANIA/ALIMANAS'))
    return c[0] if c else ''

# ------------------------------------------------------------------ documentos de Word, lo mínimo

TIPOS_XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'
RELS_XML = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'

def _tramo(texto, negrita=False, gris=False, grande=False):
    props = ''
    if negrita: props += '<w:b/>'
    if gris: props += '<w:color w:val="6F7D7C"/>'
    props += '<w:sz w:val="%d"/>' % (32 if grande else 24)
    return '<w:r><w:rPr>%s</w:rPr><w:t xml:space="preserve">%s</w:t></w:r>' % (props, html.escape(texto, quote=False))

def escribir_docx(ruta, lineas):
    """Un párrafo por línea. «# ...» en gris (nota), «clave: valor» con la clave en negrita."""
    parrafos = []
    for k, l in enumerate(lineas):
        if l.startswith('#'):
            cuerpo = _tramo(l, gris=True, grande=(k == 0), negrita=(k == 0))
        elif ':' in l:
            c, v = l.split(':', 1)
            cuerpo = _tramo(c + ':', negrita=True) + _tramo(v)
        else:
            cuerpo = _tramo(l) if l else ''
        parrafos.append('<w:p>%s</w:p>' % cuerpo)
    doc = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"><w:body>%s<w:sectPr><w:pgSz w:w="11906" w:h="16838"/><w:pgMar w:top="1134" w:right="1134" w:bottom="1134" w:left="1134" w:header="708" w:footer="708" w:gutter="0"/></w:sectPr></w:body></w:document>' % ''.join(parrafos)
    tmp = ruta + '.tmp'
    with zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as z:
        z.writestr('[Content_Types].xml', TIPOS_XML)
        z.writestr('_rels/.rels', RELS_XML)
        z.writestr('word/document.xml', doc)
    os.replace(tmp, ruta)

def leer_docx(ruta):
    """Devuelve las líneas del documento (una por párrafo; los saltos de línea dentro de un párrafo también cuentan)."""
    with zipfile.ZipFile(ruta) as z:
        x = z.read('word/document.xml').decode('utf-8')
    cuerpo = x.split('<w:body', 1)[-1]
    lineas = []
    for p in re.findall(r'<w:p[ >].*?</w:p>|<w:p/>', cuerpo, flags=re.S):
        p = re.sub(r'<w:delText[^>]*>.*?</w:delText>', '', p, flags=re.S)
        p = re.sub(r'<w:t(?:\s[^>]*)?/>', '', p)
        p = re.sub(r'<w:br[^>]*/>|<w:cr[^>]*/>', '<w:t>\n</w:t>', p)
        p = re.sub(r'<w:tab[^>]*/>', '<w:t> </w:t>', p)
        p = re.sub(r'<w:noBreakHyphen[^>]*/>', '<w:t>-</w:t>', p)
        texto = ''.join(html.unescape(t) for t in re.findall(r'<w:t(?:\s[^>]*)?>(.*?)</w:t>', p, flags=re.S))
        lineas.extend(texto.split('\n'))
    return lineas

def sin_tildes(t):
    return ''.join(c for c in unicodedata.normalize('NFD', t) if unicodedata.category(c) != 'Mn' or c == '\u0303').replace('n\u0303', 'ñ')

def limpiar(linea):
    """Quita lo que mete el teclado del móvil: espacios raros, mayúscula inicial, tildes del corrector en las claves."""
    l = linea.replace('\u00a0', ' ').replace('\u202f', ' ').replace('\u200b', '').replace('\ufeff', '').replace('：', ':').strip()
    if not l or l.startswith('#') or ':' not in l:
        return l
    c, v = l.split(':', 1)
    c = sin_tildes(c.strip().lower()).replace(' ', '_')
    v = v.strip()
    if c in EN_MINUSCULAS:
        v = v.lower()
    if c in ('capturable', 'salvaje'):
        v = sin_tildes(v).rstrip('.')
    if c == 'rareza':
        v = sin_tildes(v).rstrip('.').replace(' ', '_')
    if c == 'etapa':
        v = {'cria': 'cría'}.get(sin_tildes(v).rstrip('.'), v.rstrip('.'))
    if c in A.NUMEROS:
        v = v.rstrip('.')
    return '%s: %s' % (c, v)

# ------------------------------------------------------------------ dibujos: PNG de Drive -> dibujo de texto del juego

def png_a_texto(png, destino):
    """Pasa un PNG (cualquier tamaño) a dibujo de texto de 32 x 32 con los colores de la paleta del juego."""
    pal = {}
    for l in open(os.path.join(RAIZ, 'arte', 'paleta.txt'), encoding='utf-8'):
        l = l.rstrip('\n')
        if not l or l.startswith('//') or l[2:].strip() == 'transparente':
            continue
        v = l[2:].strip()
        pal[l[0]] = tuple(int(v[i:i + 2], 16) for i in (0, 2, 4))
    with tempfile.TemporaryDirectory() as t:
        bmp = os.path.join(t, 'd.bmp')
        r = subprocess.run(['sips', '-s', 'format', 'bmp', '-z', '32', '32', png, '--out', bmp], capture_output=True)
        if r.returncode != 0 or not os.path.exists(bmp):
            return 'no se ha podido leer el dibujo %s' % os.path.basename(png)
        d = open(bmp, 'rb').read()
    inicio, = struct.unpack_from('<I', d, 10)
    ancho, alto = struct.unpack_from('<ii', d, 18)
    bpp, = struct.unpack_from('<H', d, 28)
    if bpp not in (24, 32) or ancho != 32 or abs(alto) != 32:
        return 'el dibujo %s no se ha podido pasar a 32 x 32' % os.path.basename(png)
    paso = bpp // 8
    fila_bytes = (ancho * paso + 3) // 4 * 4
    pix = []
    for y in range(32):
        yy = y if alto < 0 else 31 - y
        fila = []
        for x in range(32):
            o = inicio + yy * fila_bytes + x * paso
            b, g, r_ = d[o], d[o + 1], d[o + 2]
            a = d[o + 3] if paso == 4 else 255
            fila.append((r_, g, b, a))
        pix.append(fila)
    con_alfa = any(px[3] < 128 for f in pix for px in f)
    fondo = None if con_alfa else pix[0][0][:3]   # sin transparencia: el color de la esquina es el fondo
    filas = []
    for f in pix:
        s = ''
        for (r_, g, b, a) in f:
            if a < 128 or (fondo is not None and abs(r_ - fondo[0]) + abs(g - fondo[1]) + abs(b - fondo[2]) < 24):
                s += '.'
            else:
                s += min(pal, key=lambda c: (pal[c][0] - r_) ** 2 + (pal[c][1] - g) ** 2 + (pal[c][2] - b) ** 2)
        filas.append(s)
    open(destino, 'w', encoding='utf-8').write('// Dibujo traído de Drive (%s) y pasado a los colores del juego\n' % os.path.basename(png) + '\n'.join(filas) + '\n')
    return ''

# ------------------------------------------------------------------ LEEME de Drive

def texto_leeme():
    campos, filas = A.leer_csv()
    l = ['# Alimañas de Pokehispania: una ficha por alimaña',
         '',
         'CÓMO SE CAMBIA UNA',
         '1. Abre su ficha (un documento de Word). En el móvil se abre con Documentos de Google y se puede escribir en ella tal cual.',
         '2. Cambia solo lo que va después de los dos puntos. Lo de antes de los dos puntos (en negrita) no se toca.',
         '3. Las líneas grises que empiezan por # son notas de ayuda: el juego no las lee.',
         '4. Cuando acabes, dile a Claude en el Mac «trae las alimañas». Las comprueba y, si están bien, las pasa al juego y lo publica.',
         '   Si una tiene un fallo no se aplica ninguna y te dice qué ficha y qué línea.',
         '',
         'OJO: NO BORRAR NI CONVERTIR',
         'Cada alimaña es un documento de Word (.docx) suelto en esta carpeta. Si un documento se borra, se mete en otra carpeta o se convierte a Documento de Google, el Mac deja de verlo: «trae las alimañas» se para y dice cuál falta, sin cambiar nada. Para quitar una alimaña de verdad hay que pedírselo a Claude, porque puede estar en partidas guardadas, en zonas del campo o en una misión.',
         'No uses tablas ni cuadros de texto: una característica por línea.',
         '',
         'CÓMO SE AÑADE UNA ALIMAÑA NUEVA',
         '1. Haz una copia de una ficha parecida y cámbiale el nombre al documento (por ejemplo «18_zorrillo»).',
         '2. Dentro, pon un «id» nuevo (en minúsculas, sin tildes ni espacios) y cambia lo demás.',
         '3. Dibujo: si quieres ponerle uno, deja en la carpeta «dibujos» una imagen PNG cuadrada que se llame como el id (por ejemplo «zorrillo.png»), con el animal mirando a la izquierda. Al traerla se pasa a los colores del juego, a 32 por 32 puntos: cuanto más sencilla, mejor queda. Si no hay dibujo, en el juego sale una silueta gris.',
         '4. Para que salga por el campo hay que decirle a Claude en qué zona («que salga en las Vegas»).',
         '',
         'QUÉ ES CADA COSA',
         'id: nombre interno. No lo cambies en una alimaña que ya exista: las partidas guardadas y el dibujo la buscan por él.',
         'nombre: el que se ve en el juego.',
         'nombre_comun, nombre_latin: el animal de verdad. Salen en el Cuaderno de campo.',
         'tipo: fuego, agua, planta, tierra, aire, noche, neutro.',
         'rareza: comun, rara, muy_rara. Cuanto más rara, más cuesta capturarla y más experiencia da al vencerla. Cuánto sale por el campo lo decide la zona, no esto.',
         'etapa: cría, joven, adulto.',
         'evoluciona_a, nivel_evolucion: en qué alimaña se convierte (su id) y a qué nivel. Vacío y 0 si no cambia.',
         'vida, ataque, defensa, velocidad: números de base. Más alto, más fuerte. Hoy van de unos 35 a 90.',
         'ataques: lista ataque:nivel, separados por una barra |. Tiene que haber alguno de nivel 1.',
         'capturable: si o no.',
         'salvaje: si = sale por el campo. no = solo la da la Profesora o aparece al crecer otra.',
         'habitat, comportamiento, dato, fuente: textos del Cuaderno de campo. «fuente» dice si el dato está contrastado.',
         '',
         'LAS ALIMAÑAS DE HOY (nombre · animal · tipo · vida / ataque / defensa / velocidad · en qué se convierte)']
    for f in filas:
        l.append('%s · %s · %s · %s / %s / %s / %s · %s' % (f['nombre'], f['nombre_comun'], f['tipo'], f['vida'], f['ataque'], f['defensa'], f['velocidad'],
                 ('%s al nivel %s' % (f['evoluciona_a'], f['nivel_evolucion'])) if f['evoluciona_a'] else 'no cambia'))
    l += ['', 'ATAQUES QUE EXISTEN (id · nombre · tipo · potencia · precisión · efecto). Potencia 0 = no quita vida, solo hace su efecto.']
    import csv
    with open(os.path.join(RAIZ, 'datos', 'ataques.csv'), encoding='utf-8-sig', newline='') as fa:
        for a in csv.DictReader(fa):
            l.append('%s · %s · %s · %s · %s%s' % (a.get('id', ''), a.get('nombre', ''), a.get('tipo', ''), a.get('potencia', ''), a.get('precision', ''), (' · ' + a['efecto']) if a.get('efecto') else ''))
    l += ['', 'Los dibujos de la carpeta «dibujos» de las alimañas que ya existían son para mirar: cambiarlos no cambia el juego, que pinta con sus propios dibujos de texto (se le piden a Claude). Solo el PNG de una alimaña NUEVA se pasa al juego, y si luego lo cambias, se vuelve a pasar.']
    return l

def escribir_leeme(drive):
    escribir_docx(os.path.join(drive, 'LEEME.docx'), texto_leeme())

# ------------------------------------------------------------------ órdenes

def fichas_drive(drive):
    docs = [d for d in glob.glob(os.path.join(drive, '*')) if d.lower().endswith('.docx') and not os.path.basename(d).upper().startswith('LEEME.') and not os.path.basename(d).startswith(('~', '.'))]
    def clave(d):
        m = re.match(r'(\d+)', os.path.basename(d))
        return (int(m.group(1)) if m else 9999, os.path.basename(d).lower())
    return sorted(docs, key=clave)

def raros(drive):
    """Cosas de la carpeta que no se van a leer y que podrían ser una ficha: se dicen, no se callan."""
    r = []
    for d in sorted(glob.glob(os.path.join(drive, '*'))):
        n = os.path.basename(d)
        if n.startswith(('~', '.')) or n == 'dibujos' or n.upper().startswith('LEEME.') or n.lower().endswith('.docx'):
            continue
        if os.path.isdir(d):
            dentro = [x for x in glob.glob(os.path.join(d, '**', '*'), recursive=True) if x.lower().endswith(('.docx', '.gdoc', '.doc'))]
            if dentro:
                r.append('la carpeta «%s» tiene %d documentos dentro: las fichas tienen que estar sueltas en ALIMANAS, no en subcarpetas' % (n, len(dentro)))
        elif n.lower().endswith('.gdoc'):
            r.append('«%s» es un Documento de Google, no un Word: el Mac no puede leerlo. En Documentos de Google: Archivo > Descargar > Microsoft Word, y deja el .docx en la carpeta (o pídeselo a Claude)' % n)
        else:
            r.append('«%s» no es un documento de Word (.docx) y no se lee' % n)
    return r

def subir(drive, pisar):
    if fichas_drive(drive) and not pisar:
        print('En Drive ya hay fichas y son las que mandan: no se pisan. (Con --pisar se sustituyen por las del Mac.)')
        return 1
    locales = sorted(glob.glob(os.path.join(A.CARPETA, '[0-9][0-9]_*.txt')))
    for ruta in locales:
        lineas = [l.rstrip('\n') for l in open(ruta, encoding='utf-8-sig')]
        escribir_docx(os.path.join(drive, os.path.basename(ruta)[:-4] + '.docx'), lineas)
    os.makedirs(os.path.join(drive, 'dibujos'), exist_ok=True)
    for png in glob.glob(os.path.join(A.CARPETA, 'dibujos', '*.png')):
        shutil.copyfile(png, os.path.join(drive, 'dibujos', os.path.basename(png)))
    escribir_leeme(drive)
    print('%d fichas subidas a %s, con sus dibujos y el LEEME' % (len(locales), drive))
    return 0

def usos_de(idf):
    """Dónde se usa una alimaña fuera de su ficha: zonas del campo, combates fijos de los mapas, inicial."""
    usos = []
    enc = json.load(open(os.path.join(RAIZ, 'datos', 'encuentros.json'), encoding='utf-8'))
    for zona, lista in enc.items():
        if isinstance(lista, list) and any(e.get('id') == idf for e in lista):
            usos.append('la zona «%s»' % zona)
    for j in glob.glob(os.path.join(RAIZ, 'datos', 'mapas', '*.json')):
        m = json.load(open(j, encoding='utf-8'))
        if any(o.get('especie') == idf for o in m.get('objetos', [])):
            usos.append('un combate del mapa «%s»' % os.path.basename(j)[:-5])
    if ('"%s"' % idf) in open(os.path.join(RAIZ, 'datos', 'config.json'), encoding='utf-8').read():
        usos.append('la configuración (¿es una inicial?)')
    return usos

def cambios(antes, filas):
    """Dice en claro qué cambia respecto a lo que había en el juego."""
    viejo = {f['id']: f for f in antes}
    hay = False
    for _, g in filas:
        v = viejo.get(g.get('id'))
        if v is None:
            print('  NUEVA: %s (%s)' % (g.get('nombre'), g.get('id'))); hay = True
            continue
        for c in g:
            if g[c] != v.get(c, ''):
                a, b = v.get(c, ''), g[c]
                print('  %s · %s: %s -> %s' % (g.get('nombre'), c, a if len(a) < 50 else a[:47] + '…', b if len(b) < 50 else b[:47] + '…')); hay = True
    for idv in viejo:
        if idv not in {g.get('id') for _, g in filas}:
            print('  QUITADA: %s' % idv); hay = True
    if not hay:
        print('  Sin cambios respecto a lo que ya había en el juego.')

def traer(drive, aplicar, quitar=()):
    docs = fichas_drive(drive)
    if not docs:
        print('No hay fichas en %s' % drive)
        return 1
    tmp = tempfile.mkdtemp(prefix='alimanas_')
    nombres = {}
    errores = ['En la carpeta de Drive: ' + r for r in raros(drive)]
    ancho = max(2, len(str(len(docs))))
    for n, d in enumerate(docs, 1):
        try:
            lineas = [limpiar(l) for l in leer_docx(d)]
        except Exception:
            errores.append('%s: no se puede abrir: no es un documento de Word válido o está estropeado' % os.path.basename(d))
            continue
        idm = ''
        for l in lineas:
            if l.startswith('id:'):
                idm = l[3:].strip()
        seguro = re.sub(r'[^a-z0-9_]', '_', idm) or 'sin_id'
        nombre = '%0*d_%s.txt' % (ancho, n, seguro)
        nombres[nombre] = os.path.basename(d)
        open(os.path.join(tmp, nombre), 'w', encoding='utf-8').write('\n'.join(lineas).rstrip() + '\n')
    carpeta_real = A.CARPETA
    A.CARPETA = tmp
    A.AVISOS.clear()
    # Dibujos de Drive: solo se pasan al juego los de alimañas que no tienen dibujo hecho a mano.
    ids_nuevos = set()
    for nombre in nombres:
        for l in open(os.path.join(tmp, nombre), encoding='utf-8'):
            if l.startswith('id:'):
                ids_nuevos.add(l[3:].strip())
    dibujos_nuevos, avisos_dibujos = [], []
    for png in sorted(glob.glob(os.path.join(drive, 'dibujos', '*'))):
        base = os.path.basename(png)
        if base.startswith(('_', '.')):
            continue
        idp, ext = os.path.splitext(base)
        if ext.lower() != '.png':
            avisos_dibujos.append('dibujos/%s no es un PNG: no se usa' % base)
            continue
        if idp not in ids_nuevos:
            avisos_dibujos.append('dibujos/%s no corresponde a ninguna alimaña (el nombre tiene que ser el id, por ejemplo «zorrillo.png»): no se usa' % base)
            continue
        destino = os.path.join(RAIZ, 'arte', 'alimanas', idp + '.txt')
        if not os.path.exists(destino):
            dibujos_nuevos.append((png, destino))
        elif open(destino, encoding='utf-8').readline().startswith('// Dibujo traído de Drive') and os.path.getmtime(png) > os.path.getmtime(destino):
            dibujos_nuevos.append((png, destino))     # un dibujo que vino de Drive y ha cambiado allí
    hechos = []
    campos, filas, errs = A.comprobar()
    errores += errs
    # Una alimaña que estaba en el juego y ya no está en Drive: no se quita sola.
    _, antes = A.leer_csv()
    faltan = [f['id'] for f in antes if f['id'] not in {g.get('id') for _, g in filas}]
    for idf in faltan:
        if idf in quitar:
            continue
        usos = usos_de(idf)
        errores.append('La alimaña «%s» está en el juego pero su ficha ya no está en Drive (¿se ha borrado, movido, convertido a Documento de Google, o se le ha cambiado el id?). No se quita sola%s. Si de verdad hay que quitarla, pídeselo a Claude' % (idf, ('; además sale en: ' + ', '.join(usos)) if usos else ''))
    for idf in quitar:
        usos = usos_de(idf)
        if idf in faltan and usos:
            errores.append('No se puede quitar «%s»: todavía sale en %s' % (idf, ', '.join(usos)))
    respaldo = {}
    if aplicar and not errores:
        for png, destino in dibujos_nuevos:
            if os.path.exists(destino):
                respaldo[destino] = open(destino, 'rb').read()
            e = png_a_texto(png, destino)
            if e:
                errores.append(e)
            else:
                hechos.append(destino)
    def con_nombre_de_drive(t):
        for temporal, real in nombres.items():
            t = t.replace(temporal, real)
        return t
    if errores:
        for h in hechos:      # no se aplica nada: tampoco los dibujos
            if h in respaldo:
                open(h, 'wb').write(respaldo[h])
            else:
                os.remove(h)
        A.CARPETA = carpeta_real
        shutil.rmtree(tmp)
        print('NO SE APLICA NADA. Cosas que arreglar en las fichas de Drive: %d' % len(errores))
        for e in errores:
            print('  - ' + con_nombre_de_drive(e))
        return 1
    if not aplicar:
        A.CARPETA = carpeta_real
        shutil.rmtree(tmp)
        print('%d fichas de Drive bien. No se ha tocado nada.' % len(filas))
        for png, _ in dibujos_nuevos:
            print('  dibujo nuevo que se pasaría al juego: %s' % os.path.basename(png))
        for a in avisos_dibujos + sorted(set(A.AVISOS)):
            print('  aviso: ' + a)
        cambios(antes, filas)
        return 0
    # Todo bien: la copia del Mac se rehace con lo de Drive y se aplica al juego.
    A.AVISOS[:] = sorted(set(A.AVISOS))
    A.aplicar(True)
    for a in avisos_dibujos:
        print('  aviso: ' + a)
    cambios(antes, filas)
    for viejo in glob.glob(os.path.join(carpeta_real, '[0-9][0-9]_*.txt')):
        os.remove(viejo)
    for nombre in sorted(nombres):
        shutil.copyfile(os.path.join(tmp, nombre), os.path.join(carpeta_real, nombre))
    A.CARPETA = carpeta_real
    shutil.rmtree(tmp)
    for h in hechos:
        print('  dibujo nuevo pasado al juego: arte/alimanas/%s' % os.path.basename(h))
    try:
        if leer_docx(os.path.join(drive, 'LEEME.docx')) != texto_leeme():
            escribir_leeme(drive)
    except Exception as e:
        print('  aviso: no se ha podido poner al día el LEEME de Drive (%s)' % e)
    print('Traídas de Drive: %d fichas. La carpeta ALIMANAS del Mac y datos/alimanas.csv quedan iguales que Drive.' % len(nombres))
    print('Para que llegue al móvil: bash herramientas/publicar_web.sh')
    return 0

if __name__ == '__main__':
    args = sys.argv[1:]
    drive = carpeta_drive()
    quitar = ()
    for op in ('--drive', '--quitar'):
        if op in args:
            i = args.index(op)
            if i + 1 >= len(args):
                print('Falta el valor de %s' % op); sys.exit(2)
            if op == '--drive': drive = os.path.abspath(args[i + 1])
            else: quitar = tuple(args[i + 1].split(','))
            del args[i:i + 2]
    pisar = '--pisar' in args
    args = [a for a in args if a != '--pisar']
    orden = args[0] if args else ''
    if orden not in ('traer', 'comprobar', 'subir'):
        print(__doc__); sys.exit(2)
    if not drive or not os.path.isdir(drive):
        print('No encuentro la carpeta de Drive POKEHISPANIA/ALIMANAS. ¿Está Drive abierto en el Mac?'); sys.exit(1)
    if orden == 'subir':
        sys.exit(subir(drive, pisar))
    sys.exit(traer(drive, orden == 'traer', quitar))
