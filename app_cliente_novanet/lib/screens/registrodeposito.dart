import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:cherry_toast/cherry_toast.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:google_ml_kit/google_ml_kit.dart';
import 'package:http/http.dart' as http;
import '../api.dart';
import '../utils/colornotifire.dart';
import 'deposito_components.dart';
import 'deposito_icons.dart';
import 'deposito_ocr.dart';

class DepositoModel {
  String pcIdentidad;
  String pcNombreCliente;
  String pcTelefonoCliente;
  double pnValordelDeposito;
  File? pcArchivo;
  String pcComentarioCliente;
  String pcIP;
  String? pcNombreArchivo;

  DepositoModel({
    required this.pcIdentidad,
    required this.pcNombreCliente,
    required this.pcTelefonoCliente,
    required this.pnValordelDeposito,
    required this.pcArchivo,
    required this.pcComentarioCliente,
    required this.pcIP,
    this.pcNombreArchivo,
  });

  Map<String, dynamic> toJson() {
    return {
      'pcIdentidad': pcIdentidad,
      'pcNombreCliente': pcNombreCliente,
      'pcTelefonoCliente': pcTelefonoCliente,
      'pnValordelDeposito': pnValordelDeposito,
      'pcArchivo': pcArchivo,
      'pcComentarioCliente': pcComentarioCliente,
      'pcIP': pcIP,
      'pcNombreArchivo': pcNombreArchivo,
    };
  }
}

class RegistroDepositoScreen extends StatefulWidget {
  final ColorNotifire notifire;
  final http.Client? client;
  final Future<File?> Function()? pickImage;
  final Future<RecognizedText> Function(File)? readText;
  const RegistroDepositoScreen(
      {Key? key,
      required this.notifire,
      this.client,
      this.pickImage,
      this.readText})
      : super(key: key);
  @override
  State<RegistroDepositoScreen> createState() => _RegistroDepositoScreenState();
}

class _RegistroDepositoScreenState extends State<RegistroDepositoScreen> {
  File? _image;
  late final http.Client _client;
  final _formKey = GlobalKey<FormState>();
  final _montoController = TextEditingController();
  final _identidadController = TextEditingController();
  final _nombreClienteController = TextEditingController();
  final _telefonoController = TextEditingController();
  final _comentarioController = TextEditingController();
  // Masked copy of the identity shown while it is locked (0801 •••• •••••).
  final _identidadVista = TextEditingController();
  final _amountFocus = FocusNode();
  final _amountKey = GlobalKey();
  bool identidad = true;
  bool _nameLocked = false;
  bool _reading = false, _sending = false, _sent = false;
  String pcIP = '';
  String? pcNombreArchivo;
  String? _error;
  String? _imageError;
  final List<String> _detectedTextLines = [];
  bool _showManualSelection = false;
  String? _selectedMontoText;
  ColorNotifire get _colors => widget.notifire;

  @override
  void initState() {
    super.initState();
    _client = widget.client ?? http.Client();
    setDatos();
    _getIPAddress().then((ip) {
      if (mounted) pcIP = ip;
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _montoController,
      _identidadController,
      _nombreClienteController,
      _telefonoController,
      _comentarioController,
      _identidadVista
    ]) {
      controller.dispose();
    }
    _amountFocus.dispose();
    if (widget.client == null) _client.close();
    super.dispose();
  }

  Future<String> _getIPAddress() async {
    try {
      final response = await _client
          .get(Uri.parse('https://api.ipify.org?format=json'))
          .timeout(const Duration(seconds: 8));
      if (response.statusCode == 200) {
        return (jsonDecode(response.body) as Map)['ip']?.toString() ?? '';
      }
    } catch (_) {/* An IP lookup failure must not block the form. */}
    return '';
  }

  Future<void> setDatos() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      _identidadController.text = prefs.getString('fcIdentidad') ?? '';
      _nombreClienteController.text = prefs.getString('fcNombreUsuario') ?? '';
      _telefonoController.text = prefs.getString('fcTelefono') ?? '';
      identidad = _identidadController.text.isEmpty;
      _identidadVista.text = _maskIdentity(_identidadController.text);
      _nameLocked = _nombreClienteController.text.isNotEmpty;
    });
  }

  String _maskIdentity(String value) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 8) return value;
    return '${digits.substring(0, 4)} •••• •••••';
  }

  double? _amount(String text) =>
      double.tryParse(text.replaceAll(',', '').trim());
  Future<void> sendDatos() async {
    if (_sending || _reading) return;
    FocusScope.of(context).unfocus();
    final valid = _formKey.currentState!.validate();
    setState(() {
      _imageError =
          _image == null ? 'Agrega el comprobante de tu depósito.' : null;
      _error = null;
    });
    if (!valid || _image == null) return;
    setState(() => _sending = true);
    try {
      final date = DateTime.now();
      final extension = _image!.path.split('.').last;
      final filename =
          '${date.year}-${date.month}-${date.day}_${date.hour}-${date.minute}_${_nombreClienteController.text}.$extension';
      final model = DepositoModel(
          pcIdentidad: _identidadController.text.trim(),
          pcNombreCliente: _nombreClienteController.text.trim(),
          pcTelefonoCliente: _telefonoController.text.trim(),
          pnValordelDeposito: _amount(_montoController.text)!,
          pcArchivo: _image,
          pcComentarioCliente: _comentarioController.text.trim(),
          pcIP: pcIP,
          pcNombreArchivo: filename);
      final bytes = await _image!.readAsBytes();
      final response = await _client
          .post(Uri.parse('${apiUrl}Servicio/SubirComprobanteDeposito'),
              headers: {
                'Content-Type': 'application/json; charset=UTF-8',
                'Accept': 'application/json'
              },
              body: jsonEncode(
                  {...model.toJson(), 'pcArchivo': base64Encode(bytes)}))
          .timeout(const Duration(seconds: 30));
      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _sent = true;
          pcNombreArchivo = _image!.path.split(RegExp(r'[/\\]')).last;
        });
      } else {
        setState(() => _error =
            'No se pudo registrar el comprobante. Vuelve a intentarlo.');
      }
    } on TimeoutException {
      if (mounted) {
        setState(() => _error =
            'No pudimos confirmar el envío. Revisa tus pagos antes de reintentar.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error =
            'No se pudo enviar el comprobante. Revisa tu conexión e inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickImage() async {
    if (_reading || _sending) return;
    try {
      final file = widget.pickImage != null
          ? await widget.pickImage!()
          : await ImagePicker()
              .pickImage(source: ImageSource.gallery)
              .then((image) => image == null ? null : File(image.path));
      if (file == null || !mounted) return;
      setState(() {
        _image = file;
        _montoController.clear();
        _reading = true;
        _imageError = null;
        _showManualSelection = false;
        _selectedMontoText = null;
        _detectedTextLines.clear();
      });
      await _extractTextFromImage();
    } catch (_) {
      if (mounted) {
        setState(() =>
            _imageError = 'No se pudo abrir la imagen. Inténtalo de nuevo.');
      }
    } finally {
      if (mounted) setState(() => _reading = false);
    }
  }

  Future<void> _extractTextFromImage() async {
    if (_image == null) return;

    final inputImage = InputImage.fromFile(_image!);
    final textRecognizer =
        widget.readText == null ? GoogleMlKit.vision.textRecognizer() : null;

    try {
      final recognizedText = widget.readText != null
          ? await widget.readText!(_image!)
          : await textRecognizer!.processImage(inputImage);
      if (!mounted) return;

      _detectedTextLines
        ..clear()
        ..addAll(receiptRows(recognizedText));
      final amounts = depositAmounts(_detectedTextLines);
      if (amounts.isEmpty) {
        _showManualMontoSelection();
      } else if (amounts.length > 1) {
        _showMultipleOptionsSelection(amounts);
      } else {
        setState(() {
          _montoController.text = _formatMonetaryOutput(amounts.keys.single);
          _selectedMontoText = amounts.values.single;
          _showManualSelection = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      if (kDebugMode) {
        print("Error OCR: $e");
      }
      CherryToast.error(
        title: const Text('Error al procesar imagen'),
        backgroundColor: widget.notifire.getbackcolor,
      ).show(context);
    } finally {
      await textRecognizer?.close();
    }
  }

  String _formatMonetaryOutput(double value) {
    final formatter = NumberFormat('#,##0.00', 'en_US');
    return formatter.format(value);
  }

  void _editAmount() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _amountFocus.requestFocus();
      final target = _amountKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(target,
            duration: const Duration(milliseconds: 250), alignment: 0.3);
      }
    });
  }

  Future<void> _showMultipleOptionsSelection(
      Map<double, String> amounts) async {
    if (!mounted) return;
    setState(() => _showManualSelection = true);
    final selected = await showDialog<DepositAmountOption>(
        context: context,
        builder: (dialogContext) => DepositAmountDialog(
            colors: _colors,
            options: [
              for (final entry in amounts.entries)
                DepositAmountOption(entry.key, entry.value)
            ],
            detectedText: _detectedTextLines.join('\n'),
            format: _formatMonetaryOutput,
            onManual: () {
              Navigator.pop(dialogContext);
              _editAmount();
            }));
    if (!mounted || selected == null) return;
    setState(() {
      _montoController.text = _formatMonetaryOutput(selected.value);
      _selectedMontoText = selected.source;
      _showManualSelection = false;
    });
  }

  void _showManualMontoSelection() {
    if (!mounted) return;
    setState(() => _showManualSelection = true);
    if (_detectedTextLines.isEmpty) {
      _editAmount();
      return;
    }
    showDialog<void>(
        context: context,
        builder: (dialogContext) => AnimatedBuilder(
            animation: _colors,
            builder: (_, __) => Dialog(
                backgroundColor: _colors.surfaceColor,
                surfaceTintColor: Colors.transparent,
                insetPadding: const EdgeInsets.all(20),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: BorderSide(color: _colors.borderColor)),
                child: ConstrainedBox(
                    constraints: BoxConstraints(
                        maxWidth: 500,
                        maxHeight:
                            MediaQuery.of(dialogContext).size.height * 0.85),
                    child: SingleChildScrollView(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(children: [
                                DepositIcon(DIcons.scanText,
                                    size: 28, color: _colors.linkColor),
                                const Spacer(),
                                SizedBox(
                                    width: 36,
                                    height: 36,
                                    child: IconButton(
                                        tooltip: 'Cerrar',
                                        padding: EdgeInsets.zero,
                                        onPressed: () =>
                                            Navigator.pop(dialogContext),
                                        icon: DepositIcon(DIcons.x,
                                            size: 20,
                                            color:
                                                _colors.secondaryTextColor))),
                              ]),
                              const SizedBox(height: 20),
                              Text('Elige el monto.',
                                  style: depositTitle(_colors, size: 25)),
                              const SizedBox(height: 20),
                              Text(
                                  'No encontramos un monto claro. Toca la línea que contiene el monto de tu depósito.',
                                  style: depositText(_colors,
                                      size: 13,
                                      height: 19 / 13,
                                      color: _colors.secondaryTextColor)),
                              const SizedBox(height: 20),
                              for (final line in _detectedTextLines)
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: Material(
                                        color: _colors.backgroundColor,
                                        shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(14),
                                            side: BorderSide(
                                                color: _colors.borderColor)),
                                        clipBehavior: Clip.antiAlias,
                                        child: InkWell(
                                            onTap: () {
                                              Navigator.pop(dialogContext);
                                              _processManualSelection(line);
                                            },
                                            child: Padding(
                                                padding:
                                                    const EdgeInsets.all(14),
                                                child: Text(line,
                                                    style: depositText(_colors,
                                                        size: 13)))))),
                              const SizedBox(height: 10),
                              DepositLink(
                                  colors: _colors,
                                  label: 'Ingresar otro monto',
                                  onPressed: () {
                                    Navigator.pop(dialogContext);
                                    _editAmount();
                                  }),
                            ]))))));
  }

  void _processManualSelection(String selectedText) {
    final values = depositAmounts([selectedText], manual: true).keys;
    if (values.length == 1) {
      setState(() {
        _montoController.text = _formatMonetaryOutput(values.first);
        _selectedMontoText = selectedText;
        _showManualSelection = false;
      });
    } else {
      _editAmount();
    }
  }

  String? _validateAmount(String? value) {
    final text = value?.trim() ?? '';
    final amount = _amount(text);
    if (text.isEmpty) return 'Ingresa el monto de tu depósito.';
    if (!RegExp(r'^(?:\d+|\d{1,3}(?:,\d{3})+)(?:\.\d{1,2})?$').hasMatch(text) ||
        amount == null ||
        !amount.isFinite ||
        amount <= 0) {
      return 'Ingresa un monto válido mayor que cero (ej.: 1,500.00).';
    }
    return null;
  }

  OutlineInputBorder _border(double radius, [Color? color, double width = 1]) =>
      OutlineInputBorder(
          borderRadius: BorderRadius.circular(radius),
          borderSide:
              BorderSide(color: color ?? _colors.borderColor, width: width));

  InputDecoration _input(String hint,
      {bool locked = false,
      double radius = 12,
      EdgeInsetsGeometry padding =
          const EdgeInsets.symmetric(horizontal: 14, vertical: 13)}) {
    final error = depositError(_colors);
    return InputDecoration(
        hintText: hint,
        hintStyle: depositText(_colors,
            size: 13, height: 19 / 13, color: _colors.secondaryTextColor),
        filled: true,
        fillColor: _colors.surfaceColor,
        isDense: true,
        border: _border(radius),
        enabledBorder: _border(radius),
        disabledBorder: _border(radius),
        focusedBorder: _border(radius, _colors.accentColor, 1.5),
        errorBorder: _border(radius, error),
        focusedErrorBorder: _border(radius, error, 1.5),
        errorStyle: depositText(_colors, size: 11, color: error),
        contentPadding: padding,
        errorMaxLines: 3,
        suffixIconConstraints:
            const BoxConstraints(minWidth: 40, minHeight: 20),
        suffixIcon: locked
            ? Padding(
                padding: const EdgeInsets.only(right: 14, left: 10),
                child: DepositIcon(DIcons.lockKeyhole,
                    size: 15, color: _colors.secondaryTextColor))
            : null);
  }

  Widget _label(String text) => Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Text(text,
          style: depositText(_colors,
              size: 11, height: 16 / 11, color: _colors.secondaryTextColor)));

  Widget _note(String text, {TextAlign align = TextAlign.left}) => Text(text,
      textAlign: align,
      style: depositText(_colors,
          size: 11, height: 16 / 11, color: _colors.secondaryTextColor));

  Widget _field(String label, TextEditingController controller,
          {bool locked = false,
          TextInputType? keyboard,
          String? Function(String?)? validator,
          String? hint,
          int lines = 1,
          double bottom = 14}) =>
      Padding(
          padding: EdgeInsets.only(bottom: bottom),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            _label(label),
            TextFormField(
                controller: controller,
                readOnly: locked || _sending,
                keyboardType: keyboard,
                minLines: lines,
                maxLines: lines,
                textInputAction:
                    lines > 1 ? TextInputAction.newline : TextInputAction.next,
                style: depositText(_colors,
                    size: 13,
                    height: 19 / 13,
                    color: locked
                        ? _colors.secondaryTextColor
                        : _colors.textColor),
                cursorColor: _colors.accentColor,
                decoration: lines > 1
                    ? _input(hint ?? label,
                        radius: 14, padding: const EdgeInsets.all(14))
                    : _input(hint ?? label, locked: locked),
                validator: validator),
          ]));

  Widget _section(String number, String text) => Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text('$number  $text',
          style:
              depositText(_colors, weight: FontWeight.w700, height: 20 / 14)));

  Widget _receipt() => DepositPanel(
      colors: _colors,
      child: Column(children: [
        if (_image == null) ...[
          Container(
              width: 52,
              height: 52,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: _colors.getpurplcolor as Color,
                  borderRadius: BorderRadius.circular(16)),
              child: DepositIcon(DIcons.imagePlus,
                  color: _colors.linkColor, size: 26)),
          const SizedBox(height: 12),
          Text('Agrega tu comprobante',
              textAlign: TextAlign.center,
              style: depositText(_colors,
                  size: 16, weight: FontWeight.w600, height: 23 / 16)),
          const SizedBox(height: 12),
          Text('Usa una imagen completa y legible.',
              textAlign: TextAlign.center,
              style: depositText(_colors,
                  size: 12,
                  height: 17 / 12,
                  color: _colors.secondaryTextColor)),
        ] else ...[
          ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: Container(
                  color: _colors.getpurplcolor as Color,
                  child: Image.file(_image!,
                      height: 180,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => SizedBox(
                          height: 120,
                          child: Center(
                              child: DepositIcon(DIcons.imagePlus,
                                  size: 40, color: _colors.linkColor)))))),
          const SizedBox(height: 12),
          Text(_image!.path.split(RegExp(r'[/\\]')).last,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: depositText(_colors,
                  size: 12,
                  height: 17 / 12,
                  color: _colors.secondaryTextColor)),
        ],
        const SizedBox(height: 12),
        SizedBox(
            width: double.infinity,
            child: DepositButton(
                colors: _colors,
                label: _reading
                    ? 'Leyendo comprobante…'
                    : _image == null
                        ? 'Seleccionar imagen'
                        : 'Cambiar imagen',
                busy: _reading,
                onPressed: _sending ? null : _pickImage)),
        if (_image != null && !_reading)
          Padding(
              padding: const EdgeInsets.only(top: 4),
              child: DepositLink(
                  colors: _colors,
                  size: 12,
                  label: 'Quitar imagen',
                  onPressed: _sending
                      ? null
                      : () => setState(() {
                            _image = null;
                            _selectedMontoText = null;
                            _showManualSelection = false;
                            _detectedTextLines.clear();
                          }))),
      ]));

  Widget _amountField() => TextFormField(
      key: _amountKey,
      controller: _montoController,
      focusNode: _amountFocus,
      readOnly: _sending,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      textInputAction: TextInputAction.done,
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
      cursorColor: _colors.accentColor,
      style: depositText(_colors,
          size: 30, weight: FontWeight.w600, height: 44 / 30),
      decoration: _input('0.00',
              radius: 16, padding: const EdgeInsets.fromLTRB(0, 18, 18, 18))
          .copyWith(
              hintStyle: depositText(_colors,
                  size: 30,
                  weight: FontWeight.w600,
                  height: 44 / 30,
                  color: _colors.secondaryTextColor),
              prefixIcon: Padding(
                  padding: const EdgeInsets.only(left: 18, right: 10),
                  child: Text('L',
                      style: depositTitle(_colors, size: 24)
                          .copyWith(color: _colors.linkColor))),
              prefixIconConstraints:
                  const BoxConstraints(minWidth: 0, minHeight: 0)),
      validator: _validateAmount);

  Widget _form() => Form(
      key: _formKey,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Tu pago, en un paso.',
            style: depositTitle(_colors, letterSpacing: -0.8)),
        const SizedBox(height: 8),
        Text('Adjunta tu comprobante y confirma los datos de tu depósito.',
            style: depositText(_colors,
                size: 13, height: 19 / 13, color: _colors.secondaryTextColor)),
        const SizedBox(height: 24),
        _section('01', 'Comprobante de pago'),
        _receipt(),
        if (_imageError != null)
          Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                  liveRegion: true,
                  child: Text(_imageError!,
                      style: depositText(_colors,
                          size: 12, color: depositError(_colors))))),
        const SizedBox(height: 12),
        _note('Te ayudamos a encontrar el monto. Revísalo antes de enviar.'),
        const SizedBox(height: 24),
        _section('02', 'Monto del depósito'),
        _amountField(),
        const SizedBox(height: 10),
        _note(_selectedMontoText != null
            ? 'Monto sugerido desde el comprobante. Confírmalo antes de enviar.'
            : 'Ingresa el monto en lempiras o usa el detectado en la imagen.'),
        if (_showManualSelection && _image != null && !_reading)
          DepositLink(
              colors: _colors,
              alignLeft: true,
              size: 12,
              weight: FontWeight.w400,
              label: 'Ver todo el texto detectado',
              onPressed: _showManualMontoSelection),
        const SizedBox(height: 24),
        _section('03', 'Tus datos'),
        _field('Nombre', _nombreClienteController,
            locked: _nameLocked,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ingresa tu nombre.'
                : null),
        _field('Identidad', identidad ? _identidadController : _identidadVista,
            locked: !identidad,
            keyboard: TextInputType.number,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ingresa tu identidad.'
                : null),
        _field('Número de teléfono', _telefonoController,
            keyboard: TextInputType.phone,
            bottom: 24,
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Ingresa tu teléfono.'
                : null),
        _field('Comentario · opcional', _comentarioController,
            lines: 3,
            bottom: 24,
            keyboard: TextInputType.multiline,
            hint: 'Agrega un detalle sobre tu depósito…'),
        if (_error != null)
          Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Semantics(
                  liveRegion: true,
                  child: Text(_error!,
                      style: depositText(_colors,
                          size: 13, color: depositError(_colors))))),
        DepositButton(
            colors: _colors,
            label: _sending ? 'Enviando comprobante…' : 'Registrar depósito',
            busy: _sending,
            onPressed: _reading ? null : sendDatos),
        const SizedBox(height: 24),
        SizedBox(
            width: double.infinity,
            child: _note(
                'El registro envía tu comprobante; no confirma la aplicación del pago.',
                align: TextAlign.center)),
      ]));

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
      animation: _colors,
      builder: (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: _colors.isDark
              ? SystemUiOverlayStyle.light
              : SystemUiOverlayStyle.dark,
          child: PopScope(
              canPop: !_sending,
              child: Scaffold(
                  backgroundColor: _colors.backgroundColor,
                  body: SafeArea(
                      child: _sent
                          ? DepositSuccess(
                              colors: _colors,
                              amount: _formatMonetaryOutput(
                                  _amount(_montoController.text)!),
                              filename: pcNombreArchivo ?? '',
                              onReturn: () => Navigator.pop(context))
                          : Column(children: [
                              DepositNavBar(
                                  colors: _colors,
                                  title: 'Registrar depósito',
                                  canGoBack: !_sending),
                              Expanded(
                                  child: GestureDetector(
                                      onTap: () =>
                                          FocusScope.of(context).unfocus(),
                                      behavior: HitTestBehavior.translucent,
                                      child: SingleChildScrollView(
                                          padding: const EdgeInsets.fromLTRB(
                                              20, 18, 20, 28),
                                          child: Center(
                                              child: ConstrainedBox(
                                                  constraints:
                                                      const BoxConstraints(
                                                          maxWidth: 560),
                                                  child: _form()))))),
                            ]))))));
}
