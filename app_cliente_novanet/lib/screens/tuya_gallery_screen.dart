import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import '../service/tuya_service.dart';
import '../widgets/tuya_page.dart';

class TuyaGalleryScreen extends StatefulWidget {
  const TuyaGalleryScreen({Key? key}) : super(key: key);
  @override
  State<TuyaGalleryScreen> createState() => _TuyaGalleryScreenState();
}

class _TuyaGalleryScreenState extends State<TuyaGalleryScreen>
    with WidgetsBindingObserver {
  final List<Map<String, dynamic>> _items = [];
  final Map<String, Future<Uint8List?>> _thumbnails = {};
  bool _busy = false, _more = false;
  String _filter = 'Todos';
  String? _error;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_busy) _load();
  }

  Future<void> _load({bool more = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (await TuyaService.mediaLibraryPermission() &&
          !await Permission.storage.request().isGranted) {
        throw PlatformException(
            code: 'MEDIA_PERMISSION',
            message:
                'Permite acceder a las capturas guardadas en este teléfono.');
      }
      final list = await TuyaService.featureList(
          'mediaLibraryList', {'offset': more ? _items.length : 0});
      if (mounted) {
        setState(() {
          if (!more) {
            _items.clear();
            _thumbnails.clear();
          }
          _items.addAll(list);
          _more = list.length == 60;
        });
      }
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(
            () => _error = 'No se pudo cargar la galería. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _date(dynamic raw) {
    final date = DateTime.fromMillisecondsSinceEpoch(
        ((raw as num?)?.toInt() ?? 0) * 1000);
    return '${date.day}/${date.month}/${date.year} · ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  Future<void> _open(Map<String, dynamic> item) async {
    if (item['video'] == true) {
      try {
        await TuyaService.openSavedVideo('${item['uri']}');
      } on PlatformException catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text(e.message ?? 'No se pudo abrir el video.')));
        }
      }
    } else {
      await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => _SavedPhoto(
                  uri: '${item['uri']}', date: _date(item['time']))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = _items
        .where((item) =>
            _filter == 'Todos' ||
            (_filter == 'Videos') == (item['video'] == true))
        .toList();
    return TuyaPage(panel: false, title: 'Capturas y grabaciones', children: [
      const Text('Guardadas en este teléfono',
          style: TextStyle(fontFamily: 'Gilroy Heavy', fontSize: 22)),
      const SizedBox(height: 8),
      const Text(
          'Fotos y videos de tus cámaras guardados con Novanet. Toca una captura para ampliarla o un video para reproducirlo.'),
      const SizedBox(height: 16),
      Wrap(spacing: 8, children: [
        for (final filter in ['Todos', 'Capturas', 'Videos'])
          ChoiceChip(
              label: Text(filter),
              selected: _filter == filter,
              onSelected: (_) => setState(() => _filter = filter))
      ]),
      Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
              onPressed: _busy ? null : () => _load(),
              icon: const Icon(Icons.refresh),
              label: const Text('Actualizar'))),
      if (_busy) const LinearProgressIndicator(),
      if (_error != null)
        Text(_error!, style: const TextStyle(color: Colors.red)),
      if (!_busy && _error == null && items.isEmpty)
        Padding(
            padding: const EdgeInsets.symmetric(vertical: 30),
            child: Column(children: [
              const Icon(Icons.photo_library_outlined, size: 48),
              const SizedBox(height: 12),
              Text(_items.isEmpty
                  ? 'Todavía no tienes capturas ni grabaciones guardadas.'
                  : 'No hay archivos de este tipo.'),
              if (_items.isEmpty)
                const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                        'Abre el video en vivo y pulsa Capturar o Grabar. Los archivos también aparecen en el álbum Novanet de la galería del teléfono.')),
            ])),
      GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: items.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.95),
          itemBuilder: (context, index) {
            final item = items[index];
            final uri = '${item['uri']}';
            final video = item['video'] == true;
            return Semantics(
                button: true,
                label:
                    '${video ? 'Reproducir video' : 'Ver captura'} · ${_date(item['time'])}',
                child: Material(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(16),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                      onTap: () => _open(item),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                                child: Stack(fit: StackFit.expand, children: [
                              FutureBuilder<Uint8List?>(
                                  future: _thumbnails.putIfAbsent(uri,
                                      () => TuyaService.mediaLibraryImage(uri)),
                                  builder: (_, snapshot) => snapshot.hasData
                                      ? Image.memory(snapshot.data!,
                                          fit: BoxFit.cover,
                                          gaplessPlayback: true,
                                          errorBuilder: (_, __, ___) =>
                                              const Icon(
                                                  Icons.broken_image_outlined))
                                      : Icon(
                                          video
                                              ? Icons.videocam_outlined
                                              : Icons.photo_outlined,
                                          size: 36)),
                              if (video)
                                const Center(
                                    child: Icon(Icons.play_circle_fill,
                                        color: Colors.white, size: 42)),
                            ])),
                            Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(_date(item['time']),
                                    style: const TextStyle(fontSize: 11))),
                          ])),
                ));
          }),
      if (_more)
        TextButton(
            onPressed: _busy ? null : () => _load(more: true),
            child: const Text('Cargar más')),
    ]);
  }
}

class _SavedPhoto extends StatefulWidget {
  const _SavedPhoto({required this.uri, required this.date});
  final String uri, date;
  @override
  State<_SavedPhoto> createState() => _SavedPhotoState();
}

class _SavedPhotoState extends State<_SavedPhoto> {
  late final Future<Uint8List?> _image;
  @override
  void initState() {
    super.initState();
    _image = TuyaService.mediaLibraryImage(widget.uri, thumbnail: false);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(widget.date)),
      body: Center(
          child: FutureBuilder<Uint8List?>(
              future: _image,
              builder: (_, snapshot) {
                if (snapshot.hasError ||
                    snapshot.connectionState == ConnectionState.done &&
                        !snapshot.hasData) {
                  return const Text(
                      'No se pudo abrir la captura. Vuelve a la galería y actualiza.',
                      style: TextStyle(color: Colors.white),
                      textAlign: TextAlign.center);
                }
                if (!snapshot.hasData) return const CircularProgressIndicator();
                return InteractiveViewer(
                    minScale: 1,
                    maxScale: 5,
                    child: Image.memory(snapshot.data!, fit: BoxFit.contain));
              })));
}
