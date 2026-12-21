// ignore_for_file: file_names, non_constant_identifier_names
import 'package:app_cliente_novanet/screens/payment_screen.dart';
import 'package:app_cliente_novanet/screens/registrodeposito.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

// Colores fijos del diseño (tema claro, igual al mock)
const Color _kDark = Color(0xFF17171C);
const Color _kGray = Color(0xFF6B6B76);
const Color _kLightGray = Color(0xFFF2F2F4);
const Color _kCream = Color(0xFFFFF4E4);
const Color _kWallet = Color(0xFFB85B08);
const Color _kBrown = Color(0xFF55320B);
const Color _kYellow = Color(0xFFFFC94D);
const Color _kOrange = Color(0xFFFF8A1F);

/// Diálogo "Opciones de pago".
/// Se llama igual que antes: DialogPago(context, notifire, fcLlaveUnica).
Future<void> DialogPago(
    BuildContext context, dynamic notifire, String fcLlaveUnica) async {
  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (BuildContext dialogContext) {
      return Dialog(
        backgroundColor: Colors.transparent,
        elevation: 0,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
        ),
        child: Container(
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          padding: const EdgeInsets.all(24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Encabezado: billetera + cerrar
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _kCream,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: const Center(
                        child: Icon(
                          Icons.account_balance_wallet_outlined,
                          size: 24,
                          color: _kWallet,
                        ),
                      ),
                    ),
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
          ),
        ),
      );
    },
  );
}

class _PaymentOptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color subtitleColor;
  final Color? backgroundColor;
  final Gradient? gradient;
  final VoidCallback onTap;

  const _PaymentOptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.subtitleColor,
    required this.onTap,
    this.backgroundColor,
    this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Ink(
        decoration: BoxDecoration(
          color: gradient == null ? backgroundColor : null,
          gradient: gradient,
          borderRadius: BorderRadius.circular(16),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Icon(icon, size: 22, color: _kDark),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _kDark,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        subtitle,
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                          height: 16 / 11,
                          color: subtitleColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 16,
                  color: _kDark,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
