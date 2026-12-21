// ignore_for_file: file_names, non_constant_identifier_names
import 'package:app_cliente_novanet/screens/payment_screen.dart';
import 'package:app_cliente_novanet/screens/registrodeposito.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';


Future<void> DialogPago(
    BuildContext context, dynamic notifire, String fcLlaveUnica) async {
  final double width = MediaQuery.of(context).size.width;
  final double height = MediaQuery.of(context).size.height;

  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext context) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Container(
          decoration: BoxDecoration(
            color: notifire.getbackcolor,
            borderRadius: BorderRadius.circular(16.0),
            boxShadow: [
              BoxShadow(
                color: notifire.getdarkscolor.withOpacity(0.15),
                blurRadius: 12,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Opciones de Pago',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Gilroy Bold',
                  fontSize: height * 0.024,
                  color: notifire.getdarkscolor,
                ),
              ),
              SizedBox(height: height * 0.02),
              GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          RegistroDepositoScreen(notifire: notifire),
                    ),
<<<<<<< Updated upstream
                  );
                },
                child: Container(
                  
                  height: height * 0.06,
decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
=======
                    Material(
                      color: _kLightGray,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(dialogContext),
                        child: const SizedBox(
                          width: 40,
                          height: 40,
                          child: Center(
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: _kGray,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),

                // Título y descripción
                Text(
                  'Opciones de pago',
                  style: GoogleFonts.manrope(
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.7,
                    color: _kDark,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Elige cómo quieres pagar tu servicio.',
                  style: GoogleFonts.inter(
                    fontSize: 14,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: _kGray,
                  ),
                ),
                const SizedBox(height: 24),

                // Métodos de pago
                // Registrar depósito: cierra el diálogo y abre RegistroDepositoScreen
                _PaymentOptionCard(
                  icon: Icons.receipt_long_outlined,
                  title: 'Registrar depósito',
                  subtitle: 'Envía tu comprobante de pago',
                  subtitleColor: _kGray,
                  backgroundColor: _kLightGray,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            RegistroDepositoScreen(notifire: notifire),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 12),
                // Pagar en línea: abre el pago con tarjeta en el navegador
                _PaymentOptionCard(
                  icon: Icons.credit_card,
                  title: 'Pagar en línea',
                  subtitle: 'Paga con tu tarjeta',
                  subtitleColor: _kBrown,
                  gradient: const LinearGradient(
                    // Equivale a linear-gradient(-105.442deg, ...) del diseño
                    begin: Alignment(0.966, -0.259),
                    end: Alignment(-0.966, 0.259),
                    colors: [_kYellow, _kOrange],
                    stops: [0.1749, 0.8251],
                  ),
                  onTap: () async {
                    if (!await launchUrl(Uri.parse(
                        'https://ppos.novanetgroup.com/PagoCuotav2?id=$fcLlaveUnica'))) {
                      throw Exception(
                          'https://ppos.novanetgroup.com/PagoCuotav2?id=$fcLlaveUnica');
                    }
                  },
                ),
                const SizedBox(height: 12),
                // Pago nativo: cierra el diálogo y abre PaymentScreen (PixelPay en la app)
                _PaymentOptionCard(
                  icon: Icons.credit_card_rounded,
                  title: 'Pago nativo',
                  subtitle: 'Paga con tarjeta directamente en la app',
                  subtitleColor: _kGray,
                  backgroundColor: _kLightGray,
                  onTap: () {
                    Navigator.pop(dialogContext);
                    if (fcLlaveUnica.trim().isEmpty) return;
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) =>
                            PaymentScreen(keyId: fcLlaveUnica),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Cancelar
                SizedBox(
                  height: 44,
                  child: TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    style: TextButton.styleFrom(
                      foregroundColor: _kGray,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'Cancelar',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: _kGray,
                      ),
                    ),
                  ),
                ),
              ],
            ),
>>>>>>> Stashed changes
          ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.attach_money,
                          color: Colors.white, size: height * 0.03),
                      SizedBox(width: width * 0.02),
                      Text(
                        'Registrar Depósito',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'Gilroy Bold',
                          fontSize: height * 0.018,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: height * 0.015),
              GestureDetector(
                onTap: () async {
                  if (!await launchUrl(Uri.parse(
                      'https://ppos.novanetgroup.com/PagoCuotav2?id=$fcLlaveUnica'))) {
                    throw Exception(
                        'https://ppos.novanetgroup.com/PagoCuotav2?id=$fcLlaveUnica');
                  }
                },
                child: Container(
                  height: height * 0.06,
                  decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.credit_card,
                          color: Colors.white, size: height * 0.03),
                      SizedBox(width: width * 0.02),
                      Text(
                        'Pagar en Línea',
                        style: TextStyle(
                          color: Colors.white,
                          fontFamily: 'Gilroy Bold',
                          fontSize: height * 0.018,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: height * 0.02),
              Align(
                alignment: Alignment.center,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancelar',
                    style: TextStyle(
                      color: notifire.getorangeprimerycolor,
                      fontFamily: 'Gilroy Medium',
                      fontSize: height * 0.016,
                    ),
                  ),
                ),
              ),
            ],  
          ),
        ),
      );
    },
  );
}