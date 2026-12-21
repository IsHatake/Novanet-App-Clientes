import 'dart:async';
import 'package:flutter/foundation.dart';
import 'dart:math' as math;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../service/chat_local.dart';
import 'chat_video.dart';

const formatos = [
  'jpg',
  'jpeg',
  'png',
  'webp',
  'mp4',
  'pdf',
  'txt',
  'docx',
  'xlsx',
  'pptx'
];

Future<XFile?> elegirAdjunto(BuildContext context) async {
  final opcion = await showModalBottomSheet<int>(
    context: context,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Adjuntar al chat',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600))),
        for (int i = 0; i < 4; i++)
          ListTile(
            leading: Icon([
              Icons.camera_alt_outlined,
              Icons.photo_outlined,
              Icons.movie_outlined,
              Icons.attach_file
            ][i]),
            title: Text([
              'Tomar foto',
              'Elegir foto',
              'Elegir video',
              'Elegir archivo'
            ][i]),
            subtitle: Text([
              'Hasta 5 MB',
              'JPG, PNG o WebP · 5 MB',
              'MP4 · 10 MB',
              'PDF, TXT, DOCX, XLSX o PPTX · 5 MB'
            ][i]),
            onTap: () => Navigator.pop(context, i),
          ),
      ]),
    ),
  );
  if (opcion == null) return null;
  final picker = ImagePicker();
  if (opcion < 2) {
    return picker.pickImage(
        source: opcion == 0 ? ImageSource.camera : ImageSource.gallery,
        maxWidth: 2048,
        maxHeight: 2048,
        imageQuality: 85);
  }
  if (opcion == 2) return picker.pickVideo(source: ImageSource.gallery);
  final result = await FilePicker.platform
      .pickFiles(type: FileType.custom, allowedExtensions: formatos);
  final item = result?.files.single;
  if (item == null || item.path == null) return null;
  return XFile(item.path!, name: item.name);
}

Future<void> enviarAdjunto(XFile file, String ticket) async {
  final ext = file.name.split('.').last.toLowerCase();
  if (!formatos.contains(ext)) {
    throw const FormatException('Formato no admitido.');
  }
  final limit = ext == 'mp4' ? 10 : 5;
  if (await file.length() > limit * 1024 * 1024) {
    throw FormatException('El archivo supera el límite de $limit MB.');
  }
  final req = http.MultipartRequest(
      'POST', chatBase.resolve('/chat-soporte/archivos/0'))
    ..headers['Authorization'] = 'Bearer $ticket'
    ..files.add(await http.MultipartFile.fromPath('archivo', file.path,
        filename: file.name));
  final res = await req.send().timeout(const Duration(minutes: 2));
  await res.stream.drain();
  switch (res.statusCode) {
    case 200:
      return;
    case 503:
      throw const FormatException(
          'Los adjuntos aún no están habilitados en el servidor.');
    case 401:
      throw const FormatException('Vuelve a iniciar sesión.');
    case 413:
      throw FormatException('El archivo supera el límite de $limit MB.');
    case 404:
      throw const FormatException(
          'Este servidor no tiene habilitada la ruta de adjuntos.');
    case 415:
      throw const FormatException(
          'El contenido no coincide con un formato admitido.');
    default:
      throw const FormatException('No se pudo enviar el archivo.');
  }
}

class AdjuntoChat extends StatefulWidget {
  final Map<String, dynamic> mensaje;
  final String ticket;
  final Color color;
  const AdjuntoChat(
      {Key? key,
      required this.mensaje,
      required this.ticket,
      required this.color})
      : super(key: key);
  @override
  State<AdjuntoChat> createState() => _AdjuntoChatState();
}

class _AdjuntoChatState extends State<AdjuntoChat> with WidgetsBindingObserver {
  bool busy = false;
  bool downloaded = false;
  bool get android =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  String get keyArchivo =>
      '${chatBase.origin}/${widget.mensaje['id']}/${widget.mensaje['bytes']}/${widget.mensaje['archivo']}';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _checkSaved();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) _checkSaved();
  }

  Future<void> _checkSaved() async {
    if (!android) return;
    try {
      final exists = await chatAndroid
          .invokeMethod<bool>('disponible', {'id': keyArchivo});
      if (mounted && !busy && exists != downloaded) {
        setState(() => downloaded = exists == true);
      }
    } on PlatformException {
      // Si el proveedor de documentos no responde se puede descargar de nuevo.
    }
  }

  Future<void> _openSaved() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final opened = await chatAndroid.invokeMethod<bool>('abrir', {
        'id': keyArchivo,
        'tipo': widget.mensaje['tipo'],
      });
      if (mounted && opened != true) {
        setState(() => downloaded = false);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'El archivo ya no está disponible. Vuelve a descargarlo.')));
      }
    } on PlatformException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error.message ?? 'No se pudo abrir el archivo.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  bool get foto => widget.mensaje['tipo'].toString().startsWith('image/');
  Future<Uint8List>? _photo;

  Future<Uint8List> _read() async {
    final m = widget.mensaje;
    final res = await http.get(
      chatBase.resolve('/chat-soporte/archivos/${m['id']}'),
      headers: {'Authorization': 'Bearer ${widget.ticket}'},
    ).timeout(const Duration(seconds: 60));
    if (res.statusCode == 401) {
      throw const FormatException(
          'Vuelve a iniciar sesión para ver el archivo.');
    }
    if (res.statusCode != 200 || res.bodyBytes.length != m['bytes']) {
      throw const FormatException(
          'El archivo no está disponible o llegó incompleto.');
    }
    return res.bodyBytes;
  }

  void _zoom(Uint8List bytes) {
    showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
              backgroundColor: Colors.black,
              insetPadding: const EdgeInsets.all(8),
              child: Stack(children: [
                Positioned.fill(
                    child: InteractiveViewer(
                        maxScale: 5,
                        child: Image.memory(bytes, fit: BoxFit.contain))),
                Positioned(
                    right: 6,
                    top: 6,
                    child: IconButton(
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.black54),
                        tooltip: 'Cerrar',
                        icon: const Icon(Icons.close, color: Colors.white),
                        onPressed: () => Navigator.pop(ctx))),
              ]),
            ));
  }

  Widget _image() {
    Widget retry() => TextButton.icon(
        onPressed: () => setState(() {
              _photo = null;
            }),
        icon: const Icon(Icons.refresh),
        label: const Text('Reintentar foto'),
        style: TextButton.styleFrom(foregroundColor: widget.color));
    return FutureBuilder<Uint8List>(
        future: _photo ??= _read(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return retry();
          final bytes = snapshot.data;
          if (bytes == null) {
            return const SizedBox(
                height: 144, child: Center(child: CircularProgressIndicator()));
          }
          return InkWell(
              onTap: () => _zoom(bytes),
              child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(minHeight: 120, maxHeight: 340),
                      child: Image.memory(bytes,
                          width: double.infinity,
                          cacheWidth: 900,
                          fit: BoxFit.contain,
                          semanticLabel: 'Ampliar foto',
                          errorBuilder: (_, __, ___) => retry()))));
        });
  }

  Future<void> open() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final m = widget.mensaje;
      final bytes = await (_photo ?? _read());
      if (!mounted) return;
      String? folder;
      if (android) {
        folder = await chatAndroid.invokeMethod<String>('guardar', {
          'id': keyArchivo,
          'nombre': m['archivo'],
          'tipo': m['tipo'],
          'bytes': bytes
        });
        if (folder == null) return;
        if (mounted) setState(() => downloaded = true);
      } else {
        final saved = await FilePicker.platform
            .saveFile(fileName: m['archivo'], bytes: bytes);
        if (saved == null) return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(folder == null
                ? 'Archivo guardado.'
                : 'Guardado en $folder · ${m['archivo']}')));
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(error is FormatException
                ? error.message
                : 'No se pudo guardar el archivo. Verifica la conexión y el espacio disponible.')));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mensaje;
    final size = m['bytes'] as int;
    final video = m['tipo'] == 'video/mp4';
    final label = size >= 1048576
        ? '${(size / 1048576).toStringAsFixed(1)} MB'
        : '${(size / 1024).ceil()} KB';
    if (foto || (video && android)) {
      return SizedBox(
          width: 320,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (foto) _image() else VideoEnChat(cargar: _read, tamano: label),
            Row(children: [
              Expanded(
                  child: Text(m['archivo'],
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: widget.color, fontSize: 12))),
              if (busy)
                const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
              else
                TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: widget.color),
                    onPressed: downloaded ? _openSaved : open,
                    icon: Icon(
                        downloaded
                            ? Icons.open_in_new
                            : Icons.download_outlined,
                        size: 17),
                    label: Text(downloaded ? 'Abrir' : 'Guardar')),
            ])
          ]));
    }
    return InkWell(
        onTap: busy ? null : (downloaded ? _openSaved : open),
        child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (busy)
                const SizedBox.square(
                    dimension: 22,
                    child: CircularProgressIndicator(strokeWidth: 2))
              else
                Icon(
                    foto
                        ? Icons.image_outlined
                        : video
                            ? Icons.movie_outlined
                            : Icons.insert_drive_file_outlined,
                    color: widget.color),
              const SizedBox(width: 10),
              Flexible(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(m['archivo'],
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: widget.color, fontWeight: FontWeight.w600)),
                    Text(
                        '${downloaded ? "Guardado" : foto ? "Ver foto" : "Descargar"} · $label',
                        style: TextStyle(color: widget.color, fontSize: 12)),
                    if (downloaded)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: OutlinedButton.icon(
                          onPressed: busy ? null : _openSaved,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: widget.color,
                            side:
                                BorderSide(color: widget.color.withOpacity(.5)),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            minimumSize: const Size(96, 40),
                          ),
                          icon: const Icon(Icons.open_in_new_rounded, size: 17),
                          label: const Text('Abrir'),
                        ),
                      ),
                  ])),
            ])));
  }
}

class EscribiendoSoporte extends StatefulWidget {
  const EscribiendoSoporte({Key? key}) : super(key: key);
  @override
  State<EscribiendoSoporte> createState() => _EscribiendoSoporteState();
}

class _EscribiendoSoporteState extends State<EscribiendoSoporte>
    with SingleTickerProviderStateMixin {
  late final controller = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1050))
    ..repeat();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 5, 16, 12),
      child: Row(children: [
        const Text('Soporte está escribiendo', style: TextStyle(fontSize: 13)),
        const SizedBox(width: 6),
        AnimatedBuilder(
            animation: controller,
            builder: (_, __) => Row(children: [
                  for (int i = 0; i < 3; i++)
                    Transform.translate(
                        offset: Offset(
                            0,
                            -4 *
                                math.max(
                                    0.0,
                                    math.sin((controller.value - i * .16) *
                                        2 *
                                        math.pi))),
                        child: const Padding(
                            padding: EdgeInsets.all(1.5),
                            child: CircleAvatar(
                                radius: 3, backgroundColor: Color(0xFFFF9B24))))
                ]))
      ]));
}
