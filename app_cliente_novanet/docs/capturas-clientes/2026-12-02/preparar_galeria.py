from pathlib import Path
from html import escape
import json
import hashlib
from PIL import Image, ImageOps, ImageDraw

root = Path(__file__).resolve().parent
# Discard only redundant captures made during this review.
for name in ('00-estado-inicial.png', '05-detalle-pago.png', '18-carrito-vacio.png', '49-recuperacion-desde-login.png'):
    (root / name).unlink(missing_ok=True)

files = sorted(root.glob('[0-9][0-9]-*.png'))
titles = {
    '03': 'Datos del perfil', '10': 'Compartir acceso por QR',
    '12': 'Cambiar contraseña', '15': 'Servicios contratados',
    '17': 'Imagen ampliada del producto', '18': 'Carrito vacío',
    '22': 'Pago en línea: confirmación del monto',
    '25': 'Acceso a hogar inteligente desde el inicio',
    '26': 'Hogar inteligente: dispositivos', '28': 'Capturas y grabaciones del teléfono',
    '29': 'Alertas de seguridad', '33': 'Desplegar ajustes de cámara',
    '34': 'Ajustes de cámara: continuación', '35': 'Ajustes de cámara: final',
    '36': 'Administrar dispositivo', '37': 'Escenas y automatizaciones',
    '39': 'Vincular dispositivo por Wi-Fi AP', '42': 'Nuevo horario',
    '43': 'Menú de usuarios familiares', '45': 'Inicio de sesión principal',
    '46': 'Inicio de sesión familiar', '47': 'Escanear QR de usuario principal',
    '48': 'Registro familiar manual: verificar DNI',
}
manifest = []
cards = []
for f in files:
    title = titles.get(f.name[:2], f.stem[3:].replace('-', ' ').capitalize())
    with Image.open(f) as im:
        im.verify()
    with Image.open(f) as im:
        size = im.size
    manifest.append(dict(archivo=f.name, titulo=title, ancho=size[0], alto=size[1], sha256=hashlib.sha256(f.read_bytes()).hexdigest()))
    cards.append(f'<article><a href="{escape(f.name)}" target="_blank"><img loading="lazy" src="{escape(f.name)}" alt="{escape(title)}"></a><h2>{f.name[:2]}. {escape(title)}</h2><a href="{escape(f.name)}" download>Descargar PNG</a></article>')

report = f'''REVISION DE NOVANET EN TELEFONO REAL — 2 de diciembre de 2026

Dispositivo: Samsung Galaxy A05 (SM-A055M), conectado por USB/ADB.
Aplicación instalada: com.prestaditonovanet.novanet, versión 2.11.1 (33), depurable.
Resultado: {len(files)} capturas PNG originales del teléfono, verificadas como imágenes válidas.
Método: navegación por los controles visibles, capturas con ADB y revisión del registro del proceso de Novanet. No se recompiló ni se modificó el código de la aplicación.

COBERTURA
Inicio, detalle de servicio, perfil, historial de pagos, referidos, formulario de referencia, usuarios familiares, formulario de familiar, QR para compartir, recuperación de contraseña, notificaciones, contacto, servicios contratados, catálogo de productos, imagen de producto, carrito, solicitudes, depósito bancario, pago web y prueba de velocidad.
Hogar inteligente: dispositivos, cámara sin conexión, galerías, alertas, horarios, formulario de horario, firmware, ajustes, administración, escenas, formulario de rutina, vinculación AP, cuenta y formulario de hogar.
Acceso público: bienvenida, inicio principal/familiar, lector QR y verificación manual del DNI principal.

HALLAZGOS
1. La cámara figura sin conexión. No se pudo validar video en vivo, audio, movimiento ni cambios físicos del equipo. Capturas 26 y 27.
2. Un ajuste de sensibilidad del sonido aparece en chino. Capturas 34 y 35. En lib/models/tuya_point.dart existe traducción de los valores de decibel_sensitivity, pero falta una etiqueta española para ese código; el nombre recibido del dispositivo termina siendo visible.
3. El catálogo queda desplazado al abrir Agregar Productos; parte del texto de ayuda aparece fuera del área visible bajo el encabezado. Captura 16. El código desplaza el contenido hasta maxScrollExtent al abrirlo.
4. El pago web carga y presenta el total y los servicios. La presentación utiliza una columna estrecha con textos pequeños en este teléfono. Captura 22. No se confirmó el monto ni se avanzó a una transacción.
5. El test de velocidad cargó y mostró un resultado. Captura 23; es una medición puntual de esta conexión, no una evaluación del servicio contratado.
6. No se encontraron coincidencias de excepciones Flutter ni errores fatales al consultar el buffer disponible del PID de Novanet. Esto no demuestra ausencia de fallos en flujos no ejecutados. Resultado en errores-runtime.txt. Se observaron mensajes FORTIFY al terminar algunas herramientas de shell; el proceso Novanet mantuvo su PID durante el recorrido, por lo que no se atribuyen a un cierre de la app.

LIMITES DEL RECORRIDO
Se usó una cuenta principal ya abierta al comenzar. No se confirmó ningún pago, compra, solicitud, alta de usuario, cambio de contraseña, rutina, horario, nombre, firmware ni desvinculación.
No se enviaron mensajes, correos de recuperación ni códigos de verificación. No se modificaron los interruptores de cámara.
No se capturaron el manual externo ni el comprobante de pago. La apertura del comprobante enlazado por Novanet en ptdto.com fue bloqueada por revisión automática porque envía a ese sitio externo el identificador privado de una transacción; se solicitó aprobación específica, sin reintentar la apertura.
No se capturaron estados de éxito posteriores a esas operaciones, acceso real de una cuenta familiar, video en vivo de la cámara desconectada, autenticación/registro/recuperación de Tuya (su sesión ya estaba abierta), ni pantallas condicionadas a permisos ausentes de esta cuenta, como monitoreo de cámaras de Novanet.
El lector QR se abrió, sin escanear códigos. El registro manual se capturó antes de verificar el DNI. La creación de hogar se cerró sin guardar.
La aplicación terminó en el inicio de sesión principal, al volver por la navegación normal. No se pulsó Cerrar sesión ni se borraron datos.
Las capturas contienen datos personales, identificadores, QR y datos de servicios visibles de la cuenta utilizada. Son material de revisión interno; no están anonimizadas para difusión pública.

ARCHIVOS
index.html: galería local con todas las capturas y enlace a cada PNG.
contacto-01.jpg y contacto-02.jpg: vistas generales de las capturas.
manifest.json: títulos, dimensiones y SHA-256 de los PNG.
capturar.ps1: herramienta de captura utilizada; requiere ADB y un teléfono autorizado.
'''
(root / 'INFORME.txt').write_text(report, encoding='utf-8')
(root / 'manifest.json').write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding='utf-8')
html = '''<!doctype html><html lang="es"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Novanet — capturas de clientes</title><style>body{margin:0;background:#f4f5f7;color:#20232b;font:16px system-ui}header{padding:32px;max-width:1200px;margin:auto}h1{margin:0 0 12px}a{color:#8c4a00}main{display:grid;grid-template-columns:repeat(auto-fill,minmax(230px,1fr));gap:24px;padding:0 32px 40px;max-width:1500px;margin:auto}article{padding:12px;background:white;border-radius:16px;box-shadow:0 3px 12px #0001}img{width:100%;height:460px;object-fit:contain;background:#eee;border-radius:10px}h2{font-size:16px}pre{white-space:pre-wrap;font:14px/1.6 system-ui}details{margin-top:20px}summary{cursor:pointer}</style><header><h1>Novanet · pantallas para clientes</h1>'''
html += f'<p>2 de diciembre de 2026 · Samsung Galaxy A05 · Novanet 2.11.1 · {len(files)} capturas.</p><p>Las imágenes contienen datos reales de la cuenta utilizada.</p><a href="INFORME.txt">Abrir informe de revisión</a><details><summary>Ver hallazgos y alcance</summary><pre>{escape(report)}</pre></details></header><main>'
html += ''.join(cards) + '</main></html>'
(root / 'index.html').write_text(html, encoding='utf-8')

for page in range((len(files) + 23) // 24):
    sheet = Image.new('RGB', (6 * 210, 4 * 500), '#e9edf2')
    draw = ImageDraw.Draw(sheet)
    for cell, f in enumerate(files[page * 24:(page + 1) * 24]):
        x, y = (cell % 6) * 210, (cell // 6) * 500
        with Image.open(f) as im:
            thumb = ImageOps.contain(im.convert('RGB'), (198, 452))
        sheet.paste(thumb, (x + (210-thumb.width)//2, y+5))
        draw.text((x+6, y+463), f.stem[:28], fill='#20232b')
    sheet.save(root / f'contacto-{page+1:02}.jpg', quality=88)
print(json.dumps({'capturas': len(files), 'galeria': str(root / 'index.html'), 'bytes_png': sum(f.stat().st_size for f in files)}, ensure_ascii=False))
