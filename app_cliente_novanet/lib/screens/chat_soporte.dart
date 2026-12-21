import 'dart:async';
import 'chat_adjuntos.dart';
import 'package:app_cliente_novanet/service/chat_local.dart';
import 'package:app_cliente_novanet/utils/color.dart';
import 'package:app_cliente_novanet/utils/colornotifire.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:signalr_netcore/signalr_client.dart';

// Diseño "Novanet · Soporte", alineado con el home y el historial de pagos:
// encabezado con el degradado del home (navy -> ámbar), superficies, radios y
// sombras de HomePanel, y burbujas del cliente con el degradado amarillo ->
// naranja de las tarjetas destacadas. Todos los colores salen de ColorNotifire
// para que funcione en modo claro y oscuro. La lógica de SignalR se mantiene
// igual que en la versión original.

const Color _kNavyStart = Color(0xFF0D0D10);
const Color _kNavyMid = Color(0xFF29231C);
const Color _kNavyEnd = Color(0xFF785021);
const Color _kYellow = Color(0xFFFFC94D);
const Color _kOrange = Color(0xFFFF8A1F);
const Color _kAmberText = Color(0xFFB85B08);
const Color _kOnline = Color(0xFF34D399);
const Color _kOffline = Color(0xFFF87171);

class ChatSoporte extends StatefulWidget {
  final String? ticket;
  const ChatSoporte({Key? key, required this.ticket}) : super(key: key);

  @override
  State<ChatSoporte> createState() => _ChatSoporteState();
}

class _ChatSoporteState extends State<ChatSoporte> with WidgetsBindingObserver {
  bool _connecting = false;
  bool _wasPaused = false;
  Timer? _resumeTimer;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      _wasPaused = true;
      _stopTyping();
      _resumeTimer?.cancel();
    } else if (state == AppLifecycleState.resumed && _wasPaused) {
      _wasPaused = false;
      _syncAfterResume();
    }
  }

  void _syncAfterResume() {
    if (!mounted || _connecting) return;
    _resumeTimer?.cancel();
    if (_ready && _hub.state == HubConnectionState.Connected) {
      _load();
    } else if (_hub.state == HubConnectionState.Disconnected) {
      _connect();
    } else {
      _resumeTimer = Timer(const Duration(seconds: 5), () {
        if (mounted && !_ready && !_wasPaused) _connect();
      });
    }
  }

  final _input = TextEditingController();
  final _messages = <Map<String, dynamic>>[];
  late final HubConnection _hub;
  bool _ready = false, _retry = false, _sending = false, _more = false;
  String _status = 'Conectando…';
  int _version = 0;
  final _typing = <Object, Timer>{};
  Timer? _idle;
  DateTime? _lastTyping;

  void _edit(String value) {
    if (!_ready || value.trim().isEmpty) return _stopTyping();
    final now = DateTime.now();
    if (_lastTyping == null ||
        now.difference(_lastTyping!).inMilliseconds >= 1200) {
      _lastTyping = now;
      _hub.send('Escribiendo', args: [0, true]).catchError((_) {});
    }
    _idle?.cancel();
    _idle = Timer(const Duration(seconds: 2), _stopTyping);
  }

  void _stopTyping() {
    _idle?.cancel();
    if (_lastTyping == null) return;
    _lastTyping = null;
    if (_ready) _hub.send('Escribiendo', args: [0, false]).catchError((_) {});
  }

  void _resetTyping() {
    _stopTyping();
    for (final timer in _typing.values) {
      timer.cancel();
    }
    _typing.clear();
  }

  Future<void> _attach() async {
    _stopTyping();
    try {
      final file = await elegirAdjunto(context);
      if (!mounted || file == null) return;
      // La carga usa HTTPS y sigue siendo válida al volver de cámara o galería
      // aunque Android haya suspendido el WebSocket en segundo plano.
      setState(() => _sending = true);
      await enviarAdjunto(file, widget.ticket!);
      if (mounted) {
        _syncAfterResume();
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Adjunto enviado.')));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(e is FormatException
                ? e.message
                : 'No se pudo confirmar el envío del adjunto.')));
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  late ColorNotifire notifire;
  bool get _isDark => notifire.isDark;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hub = HubConnectionBuilder()
        .withUrl(chatBase.resolve('/chat-soporte').toString())
        .withAutomaticReconnect()
        .build();
    _hub.keepAliveIntervalInMilliseconds = 10000;
    _hub.serverTimeoutInMilliseconds = 60000;
    _hub.on('Cambio', (_) => _load());
    _hub.on('Escribiendo', (args) {
      if (!mounted || args == null || args.length != 3 || args[0] != 0) return;
      final sender = args[2]!;
      setState(() { 
        _typing.remove(sender)?.cancel();
        if (args[1] == true) {
          _typing[sender] = Timer(const Duration(seconds: 4), () {
            if (mounted) {
              setState(() {
                _typing.remove(sender);
              });
            }
          });
        }
      });
    });
    _hub.onreconnecting(({error}) => _state('Reconectando…'));
    _hub.onreconnected(({connectionId}) => _enter());
    _hub.onclose(({error}) => _state('Sin conexión', retry: true));
    _connect();
  }

  void _state(String text, {bool ready = false, bool retry = false}) {
    if (!mounted) return;
    setState(() {
      if (!ready) {
        ++_version;
        _resetTyping();
      } else {
        _resumeTimer?.cancel();
      }
      _ready = ready;
      _retry = retry;
      _status = text;
    });
  }

  Future<void> _connect() async {
    if (_connecting || !mounted) return;
    if (widget.ticket == null || widget.ticket!.isEmpty) {
      _state('Chat no disponible. Vuelve a iniciar sesión.');
      return;
    }
    _connecting = true;
    try {
      await _hub.stop();
      if (!mounted) return;
      _state('Conectando…');
      await _hub.start();
      await _enter();
    } catch (_) {
      _state('Sin conexión', retry: true);
    } finally {
      _connecting = false;
    }
  }

  Future<void> _enter() async {
    if (!mounted) return;
    try {
      await _hub.invoke('Entrar', args: [widget.ticket!]);
      await _load();
    } catch (_) {
      _state('Vuelve a iniciar sesión para continuar.', retry: true);
    }
  }

  Future<void> _load({int before = 0}) async {
    if (!mounted) return;
    final version = ++_version;
    try {
      final result = await _hub.invoke('Historial', args: [0, before]) as List;
      if (!mounted || version != _version) return;
      if (before == 0) _messages.clear();
      _messages.addAll(result.cast<Map<String, dynamic>>());
      _more = result.length == 50;
      _state(chatLocal ? 'En línea · Local' : 'En línea', ready: true);
    } catch (_) {
      if (version == _version) _state('No se pudo cargar el chat', retry: true);
    }
  }

  Future<void> _send() async {
    final text = _input.text.trim();
    if (!_ready || _sending || text.isEmpty) return;
    if (text.length > 2000) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Máximo 2000 caracteres.')));
      return;
    }
    _stopTyping();
    setState(() => _sending = true);
    try {
      await _hub.invoke('Enviar', args: [0, text]);
      if (mounted) _input.clear();
    } catch (_) {
      _state('No se confirmó el envío', retry: true);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _resumeTimer?.cancel();
    _resetTyping();
    _hub.stop();
    _input.dispose();
    super.dispose();
  }

  // ---------- Estilos (mismos del home) ----------

  TextStyle _title({double size = 23, Color? color}) => GoogleFonts.manrope(
        fontSize: size,
        height: 1.2,
        fontWeight: FontWeight.w800,
        letterSpacing: -size * 0.025,
        color: color ?? notifire.getdarkscolor,
      );

  TextStyle _text({
    double size = 14,
    FontWeight weight = FontWeight.w400,
    Color? color,
    double height = 1.4,
  }) =>
      GoogleFonts.inter(
        fontSize: size,
        height: height,
        fontWeight: weight,
        color: color ?? notifire.getdarkscolor,
      );

  List<BoxShadow> get _panelShadow => [
        BoxShadow(
          color: const Color(0xFF0A0A0F).withOpacity(_isDark ? 0.2 : 0.10),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ];

  Color get _statusDotColor =>
      _ready ? _kOnline : (_retry ? _kOffline : _kYellow);

  // ---------- Burbujas ----------

  String _timeLabel(Map<String, dynamic> message) {
    final date =
        DateTime.tryParse(message['fecha']?.toString() ?? '')?.toLocal();
    if (date == null) return '';
    final local = MaterialLocalizations.of(context);
    return '${local.formatShortDate(date)} · ${TimeOfDay.fromDateTime(date).format(context)}';
  }

  Widget _bubble(Map<String, dynamic> message) {
    final agent = message['soporte'] == true;
    final texto = message['texto']?.toString() ?? '';
    final timeLabel = _timeLabel(message);

    final bubble = Container(
      constraints:
          BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * .78),
      margin: const EdgeInsets.symmetric(vertical: 5),
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 9),
      decoration: BoxDecoration(
        color: agent ? notifire.getbackcolor : null,
        gradient: agent
            ? null
            : const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [_kYellow, _kOrange],
              ),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(agent ? 4 : 18),
          bottomRight: Radius.circular(agent ? 18 : 4),
        ),
        border: agent
            ? Border.all(color: (notifire.borderColor).withOpacity(0.7))
            : null,
        boxShadow: agent
            ? [
                BoxShadow(
                  color:
                      const Color(0xFF0A0A0F).withOpacity(_isDark ? 0.2 : 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 5),
                ),
              ]
            : const [
                BoxShadow(
                  color: Color(0x33F96D12),
                  blurRadius: 16,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (agent) ...[
            Text(
              'Soporte Novanet',
              style: _text(
                size: 12,
                weight: FontWeight.w700,
                color: _isDark ? _kYellow : _kAmberText,
              ),
            ),
            const SizedBox(height: 4),
          ],
          if (message['archivo'] != null)
            AdjuntoChat(
                key: ValueKey(message['id']),
                mensaje: message,
                ticket: widget.ticket!,
                color: agent ? notifire.getdarkscolor : darkColor)
          else
            Text(
              texto,
              style: agent
                  ? _text(size: 14.5, height: 1.38)
                  : _text(
                      size: 14.5,
                      weight: FontWeight.w500,
                      height: 1.38,
                      color: darkColor,
                    ),
            ),
          if (timeLabel.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              timeLabel,
              style: _text(
                size: 10.5,
                weight: FontWeight.w500,
                color: agent
                    ? notifire.getdarkgreycolor
                    : darkColor.withOpacity(0.65),
              ),
            ),
          ],
        ],
      ),
    );

    return Align(
      key: ValueKey<int>(message['id']),
      alignment: agent ? Alignment.centerLeft : Alignment.centerRight,
      child: bubble,
    );
  }

  Widget _buildOlderButton() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Center(
          child: Material(
            color: notifire.getbackcolor,
            shape: StadiumBorder(
              side: BorderSide(color: (notifire.borderColor).withOpacity(0.9)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => _load(before: _messages.last['id']),
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.history_rounded,
                        size: 17, color: notifire.getorangeprimerycolor),
                    const SizedBox(width: 6),
                    Text(
                      'Ver anteriores',
                      style: _text(
                        size: 12.5,
                        weight: FontWeight.w600,
                        color: notifire.getorangeprimerycolor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  // ---------- Encabezado ----------

  Widget _buildHeader() => Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: [_kNavyStart, _kNavyMid, _kNavyEnd],
            stops: [0, 0.45, 1],
          ),
          borderRadius: BorderRadius.vertical(bottom: Radius.circular(30)),
        ),
        child: SafeArea(
          bottom: false,
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1040),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 16, 18),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Regresar',
                      icon: const Icon(Icons.arrow_back_rounded,
                          color: Colors.white, size: 24),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: _kYellow.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(color: _kYellow.withOpacity(0.28)),
                      ),
                      child: const Center(
                        child: Icon(Icons.headset_mic_outlined,
                            size: 21, color: _kYellow),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Soporte Novanet',
                            style: _title(size: 19, color: Colors.white),
                          ),
                          const SizedBox(height: 4),
                          // El estado puede ser largo ("Vuelve a iniciar sesión
                          // para continuar."), así que se deja crecer en varias
                          // líneas en lugar de recortarlo.
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 5),
                                child: Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: _statusDotColor,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color:
                                            _statusDotColor.withOpacity(0.45),
                                        blurRadius: 6,
                                        spreadRadius: 1,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 7),
                              Expanded(
                                child: Text(
                                  _status,
                                  style: _text(
                                    size: 12.5,
                                    weight: FontWeight.w500,
                                    height: 1.35,
                                    color: Colors.white.withOpacity(0.82),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (_retry) ...[
                      const SizedBox(width: 8),
                      _buildReconnectPill(),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _buildReconnectPill() => Material(
        color: Colors.white.withOpacity(0.14),
        shape: StadiumBorder(
          side: BorderSide(color: Colors.white.withOpacity(0.22)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: _connect,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.refresh_rounded,
                    size: 16, color: Colors.white),
                const SizedBox(width: 5),
                Text(
                  'Reconectar',
                  style: _text(
                      size: 12, weight: FontWeight.w600, color: Colors.white),
                ),
              ],
            ),
          ),
        ),
      );

  // ---------- Lista y estado vacío ----------

  Widget _buildMessageList() => ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        itemCount: _messages.length + (_more ? 1 : 0),
        findChildIndexCallback: (key) {
          if (key is! ValueKey<int>) return null;
          final index = _messages.indexWhere((m) => m['id'] == key.value);
          return index < 0 ? null : index;
        },
        itemBuilder: (_, index) => index == _messages.length
            ? _buildOlderButton()
            : _bubble(_messages[index]),
      );

  Widget _buildEmptyState() {
    final connecting = !_ready && !_retry;
    final String title = _ready ? '¿En qué podemos ayudarte?' : _status;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
        child: Container(
          width: double.infinity,
          constraints: const BoxConstraints(maxWidth: 520),
          padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 22),
          decoration: BoxDecoration(
            color: notifire.getbackcolor,
            borderRadius: BorderRadius.circular(20),
            boxShadow: _panelShadow,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 56,
                width: 56,
                decoration: BoxDecoration(
                  color: _isDark
                      ? _kOrange.withOpacity(0.16)
                      : const Color(0xFFFFF4E4),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Center(
                  child: connecting
                      ? SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: _isDark ? _kYellow : _kAmberText,
                          ),
                        )
                      : Icon(
                          _retry
                              ? Icons.wifi_off_rounded
                              : Icons.headset_mic_outlined,
                          size: 27,
                          color: _isDark ? _kYellow : _kAmberText,
                        ),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                title,
                textAlign: TextAlign.center,
                style: _title(size: 18),
              ),
              if (_ready) ...[
                const SizedBox(height: 6),
                Text(
                  'Escríbenos y nuestro equipo de soporte te atenderá aquí mismo.',
                  textAlign: TextAlign.center,
                  style: _text(size: 13, color: notifire.getdarkgreycolor),
                ),
              ],
              if (_retry) ...[
                const SizedBox(height: 20),
                DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [_kYellow, _kOrange],
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x33F96D12),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: _connect,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 12),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.refresh_rounded,
                                size: 18, color: darkColor),
                            const SizedBox(width: 7),
                            Text(
                              'Reconectar',
                              style: _text(
                                size: 13.5,
                                weight: FontWeight.w700,
                                color: darkColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------- Barra para escribir ----------

  Widget _buildComposer() {
    final enabled = _ready && !_sending;
    final fieldFill =
        _isDark ? const Color(0xFF27272E) : const Color(0xFFF2F2F4);

    return Container(
      decoration: BoxDecoration(
        color: notifire.getbackcolor,
        border: Border(
          top: BorderSide(color: (notifire.borderColor).withOpacity(0.7)),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0A0A0F).withOpacity(_isDark ? 0.25 : 0.06),
            blurRadius: 18,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1040),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  IconButton(
                    tooltip: 'Adjuntar foto, video o documento',
                    onPressed: enabled ? _attach : null,
                    icon: Icon(Icons.attach_file_rounded,
                        color: notifire.getorangeprimerycolor),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _input,
                      onChanged: _edit,
                      readOnly: _sending,
                      minLines: 1,
                      maxLines: 4,
                      maxLength: 2000,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.newline,
                      keyboardType: TextInputType.multiline,
                      cursorColor: notifire.getorangeprimerycolor,
                      style: _text(size: 14.5, height: 1.35),
                      decoration: InputDecoration(
                        hintText: 'Escribe un mensaje',
                        hintStyle:
                            _text(size: 14.5, color: notifire.getdarkgreycolor),
                        counterText: '',
                        filled: true,
                        fillColor: fieldFill,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 13),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide.none,
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: BorderSide(
                            color: notifire.getorangeprimerycolor
                                .withOpacity(0.55),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Tooltip(
                    message: 'Enviar',
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        color: enabled || _sending ? null : fieldFill,
                        gradient: enabled || _sending
                            ? const LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [_kYellow, _kOrange],
                              )
                            : null,
                        boxShadow: enabled
                            ? const [
                                BoxShadow(
                                  color: Color(0x33F96D12),
                                  blurRadius: 14,
                                  offset: Offset(0, 6),
                                ),
                              ]
                            : null,
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: enabled ? _send : null,
                          child: Center(
                            child: _sending
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.2,
                                      color: darkColor,
                                    ),
                                  )
                                : Icon(
                                    Icons.send_rounded,
                                    size: 21,
                                    color: enabled
                                        ? darkColor
                                        : notifire.getdarkgreycolor
                                            .withOpacity(0.6),
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    notifire = Provider.of<ColorNotifire>(context);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: notifire.getprimerycolor,
        body: Column(
          children: [
            _buildHeader(),
            Expanded(
              child:
                  _messages.isEmpty ? _buildEmptyState() : _buildMessageList(),
            ),
            if (_typing.isNotEmpty) const EscribiendoSoporte(),
            _buildComposer(),
          ],
        ),
      ),
    );
  }
}
