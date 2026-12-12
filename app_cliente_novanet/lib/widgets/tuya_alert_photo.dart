import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../service/tuya_service.dart';

class TuyaAlertPhotoCard extends StatelessWidget {
  const TuyaAlertPhotoCard(
      {Key? key,
      required this.deviceId,
      required this.alertId,
      required this.count,
      required this.title,
      required this.time})
      : super(key: key);
  final String deviceId, alertId, title, time;
  final int count;
  @override
  Widget build(BuildContext context) => Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
          onTap: count == 0
              ? null
              : () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => _AlertPhotos(
                          deviceId: deviceId,
                          alertId: alertId,
                          count: count,
                          title: '$title · $time'))),
          child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(children: [
                SizedBox(
                    width: 100,
                    height: 76,
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: count > 0
                            ? _Photo(
                                deviceId: deviceId,
                                alertId: alertId,
                                index: 0,
                                thumbnail: true)
                            : const Icon(Icons.shield_outlined, size: 32))),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(title,
                          style: const TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(time),
                      Text(
                          count > 0
                              ? '$count ${count == 1 ? 'foto' : 'fotos'} · Toca para ampliar'
                              : 'Sin foto adjunta',
                          style: const TextStyle(fontSize: 12)),
                    ])),
                if (count > 0) const Icon(Icons.chevron_right),
              ]))));
}

class _AlertPhotos extends StatefulWidget {
  const _AlertPhotos(
      {required this.deviceId,
      required this.alertId,
      required this.count,
      required this.title});
  final String deviceId, alertId, title;
  final int count;
  @override
  State<_AlertPhotos> createState() => _AlertPhotosState();
}

class _AlertPhotosState extends State<_AlertPhotos> {
  int _page = 0;
  @override
  Widget build(BuildContext context) => Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(widget.title, style: const TextStyle(fontSize: 16))),
      body: Column(children: [
        Expanded(
            child: PageView.builder(
                itemCount: widget.count,
                onPageChanged: (page) => setState(() => _page = page),
                itemBuilder: (_, index) => _Photo(
                    key: ValueKey(index),
                    deviceId: widget.deviceId,
                    alertId: widget.alertId,
                    index: index,
                    thumbnail: false))),
        SafeArea(
            top: false,
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                    'Foto ${_page + 1} de ${widget.count}${widget.count > 1 ? ' · Desliza para ver más' : ''}',
                    style: const TextStyle(color: Colors.white)))),
      ]));
}

class _Photo extends StatefulWidget {
  const _Photo(
      {Key? key,
      required this.deviceId,
      required this.alertId,
      required this.index,
      required this.thumbnail})
      : super(key: key);
  final String deviceId, alertId;
  final int index;
  final bool thumbnail;
  @override
  State<_Photo> createState() => _PhotoState();
}

class _PhotoState extends State<_Photo> {
  late Future<Uint8List?> _image;
  void _load() {
    _image = TuyaService.securityAlertImage(widget.deviceId, widget.alertId,
        index: widget.index, thumbnail: widget.thumbnail);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    // These are private, short-lived alert previews. Do not retain their
    // decoded textures when scrolling away or returning to the live camera.
    _image.then<void>((bytes) {
      if (bytes != null) MemoryImage(bytes).evict();
    }).catchError((Object _) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<Uint8List?>(
      future: _image,
      builder: (_, snapshot) {
        if (snapshot.hasError ||
            snapshot.connectionState == ConnectionState.done &&
                !snapshot.hasData) {
          if (widget.thumbnail) {
            return const Tooltip(
                message: 'Toca la alerta para volver a cargar su foto',
                child: Icon(Icons.broken_image_outlined));
          }
          return Center(
              child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const Text(
                        'La foto no está disponible. Puede haber vencido su tiempo de conservación.',
                        style: TextStyle(color: Colors.white),
                        textAlign: TextAlign.center),
                    TextButton(
                        onPressed: () => setState(_load),
                        child: const Text('Reintentar')),
                  ])));
        }
        if (!snapshot.hasData) {
          return const Center(
              child: SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2)));
        }
        final image = Image.memory(snapshot.data!,
            fit: widget.thumbnail ? BoxFit.cover : BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                const Icon(Icons.broken_image_outlined, color: Colors.grey));
        return widget.thumbnail
            ? image
            : Center(
                child:
                    InteractiveViewer(minScale: 1, maxScale: 5, child: image));
      });
}
