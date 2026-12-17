import 'home_reference_icons.dart';
import 'package:flutter/material.dart';
import 'home_components.dart';

const homeHeaderGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [Color(0xFF0D0D10), Color(0xFF29231C), Color(0xFF785021)],
    stops: [0, 0.45, 1]);

const homeDarkGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF2A2A32), Color(0xFF17171C)]);
const homeOrangeGradient = LinearGradient(
    begin: Alignment.topRight,
    end: Alignment.bottomLeft,
    colors: [Color(0xFFFFC24A), Color(0xFFFF7A18)]);

class HomeConnectionHero extends StatelessWidget {
  final VoidCallback onManage;
  const HomeConnectionHero({Key? key, required this.onManage})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return DecoratedBox(
        decoration: const BoxDecoration(gradient: homeHeaderGradient),
        child: CustomPaint(
            key: const ValueKey('home-hero-rounded'),
            foregroundPainter: _HomeHeroCorners(c.background),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 22),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 11, vertical: 5),
                            decoration: BoxDecoration(
                                color: const Color(0x14FFFFFF),
                                border:
                                    Border.all(color: const Color(0x2EFFFFFF)),
                                borderRadius: BorderRadius.circular(99)),
                            child:
                                Row(mainAxisSize: MainAxisSize.min, children: [
                              const HomeIcon(Icons.bolt,
                                  size: 16, color: HomeColors.orange),
                              const SizedBox(width: 7),
                              Flexible(
                                  child: Text('TU CONEXIÓN NOVANET',
                                      style: homeText(c,
                                              size: 10,
                                              weight: FontWeight.w700,
                                              color: const Color(0xFFFFD48A))
                                          .copyWith(letterSpacing: 1.3)))
                            ]))),
                    const SizedBox(height: 14),
                    LayoutBuilder(builder: (context, box) {
                      final illustration = Container(
                          width: 68,
                          height: 68,
                          decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: homeOrangeGradient,
                              boxShadow: [
                                BoxShadow(
                                    color: Color(0x66FF8A1F),
                                    blurRadius: 26,
                                    offset: Offset(0, 8))
                              ]),
                          child: const HomeIcon(Icons.wifi,
                              size: 36, color: HomeColors.ink));
                      final headline = Text('¡Más velocidad a tu alcance!',
                          style: homeTitle(c,
                              size: box.maxWidth > 600 ? 40 : 28,
                              color: Colors.white));
                      if (box.maxWidth < 300 ||
                          MediaQuery.textScalerOf(context).scale(1) > 1.3) {
                        return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              headline,
                              const SizedBox(height: 16),
                              illustration
                            ]);
                      }
                      return Row(children: [
                        Expanded(child: headline),
                        const SizedBox(width: 12),
                        illustration
                      ]);
                    }),
                    const SizedBox(height: 14),
                    OutlinedButton(
                        onPressed: onManage,
                        style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFE2E2E7),
                            backgroundColor: const Color(0x14FFFFFF),
                            side: const BorderSide(color: Color(0x2EFFFFFF)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 11),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(99))),
                        child: Row(children: [
                          Expanded(
                              child: Text('Gestiona tu red y tu wifi',
                                  style: homeText(c,
                                      size: 13,
                                      weight: FontWeight.w600,
                                      color: const Color(0xFFE2E2E7)))),
                          const HomeIcon(Icons.north_east,
                              color: HomeColors.orange, size: 20)
                        ])),
                  ]),
            )));
  }
}

class HomeNetworkBanner extends StatelessWidget {
  final List<Map<String, dynamic>> services;
  const HomeNetworkBanner({Key? key, required this.services}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    final active =
        services.where((s) => s['fiEstadoServicio']?.toString() == '1').length;
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
            gradient: const RadialGradient(
                center: Alignment(0.9, -0.9),
                radius: 1.5,
                colors: [
                  Color(0xFF614326),
                  Color(0xFF2B2B33),
                  Color(0xFF1C1C22)
                ],
                stops: [
                  0,
                  0.45,
                  1
                ]),
            borderRadius: BorderRadius.circular(22),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x260A0A0F),
                  blurRadius: 20,
                  offset: Offset(0, 8))
            ]),
        child: Row(children: [
          Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                  color: const Color(0x14FFFFFF),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                  borderRadius: BorderRadius.circular(15)),
              child: const HomeIcon(Icons.wifi,
                  color: HomeColors.orange, size: 25)),
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text('Tus servicios Novanet',
                    style: homeTitle(c, size: 16, color: Colors.white)),
                const SizedBox(height: 4),
                Text(
                    '$active ${active == 1 ? 'servicio activo' : 'servicios activos'}',
                    style:
                        homeText(c, size: 12, color: const Color(0xFFA1A1AB))),
              ])),
          if (active > 0 &&
              MediaQuery.sizeOf(context).width >= 360 &&
              MediaQuery.textScalerOf(context).scale(1) <= 1.3) ...[
            const SizedBox(width: 10),
            Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                    color: const Color(0x262E9E63),
                    border: Border.all(color: const Color(0x665FC98F)),
                    borderRadius: BorderRadius.circular(99)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                          color: Color(0xFF6FD69A), shape: BoxShape.circle)),
                  const SizedBox(width: 6),
                  Text('Activo',
                      style: homeText(c,
                          size: 11,
                          weight: FontWeight.w600,
                          color: const Color(0xFF6FD69A))),
                ])),
          ],
        ]));
  }
}

class HomeSmartAccess extends StatelessWidget {
  final VoidCallback onTap;
  const HomeSmartAccess({Key? key, required this.onTap}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    return Container(
        decoration: const BoxDecoration(
            gradient: homeDarkGradient,
            borderRadius: BorderRadius.all(Radius.circular(18)),
            boxShadow: [
              BoxShadow(
                  color: Color(0x260A0A0F),
                  blurRadius: 20,
                  offset: Offset(0, 8))
            ]),
        child: Material(
            color: Colors.transparent,
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(18),
              child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(children: [
                    Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                            color: const Color(0x14FFFFFF),
                            border: Border.all(color: const Color(0x33FFFFFF)),
                            borderRadius: BorderRadius.circular(15)),
                        child: const HomeIcon(Icons.home_outlined,
                            color: HomeColors.orange, size: 26)),
                    const SizedBox(width: 12),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text('Hogar inteligente',
                              style:
                                  homeTitle(c, size: 16, color: Colors.white)),
                          const SizedBox(height: 4),
                          Text('Administra tus dispositivos',
                              style: homeText(c,
                                  size: 12, color: const Color(0xFFA1A1AB))),
                        ])),
                    const SizedBox(width: 10),
                    const HomeIcon(Icons.north_east,
                        color: HomeColors.orange, size: 20),
                  ])),
            )));
  }
}

class HomeMainNavigation extends StatelessWidget {
  final int selected;
  final ValueChanged<int> onSelected;
  const HomeMainNavigation(
      {Key? key, required this.selected, required this.onSelected})
      : super(key: key);
  @override
  Widget build(BuildContext context) {
    final c = HomeColors.of(context);
    const labels = ['Inicio', 'Servicios', 'Pagos', 'Ayuda'];
    const icons = [
      Icons.home_outlined,
      Icons.wifi,
      Icons.account_balance_wallet_outlined,
      Icons.headset_mic_outlined
    ];
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
          color: HomeColors.navy,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
          boxShadow: [
            BoxShadow(
                color: Color(0x1F0A0A0F), blurRadius: 20, offset: Offset(0, -6))
          ]),
      child: SafeArea(
          top: false,
          child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: List.generate(
                          4,
                          (i) => Expanded(
                              child: Semantics(
                                  selected: selected == i,
                                  button: true,
                                  child: InkWell(
                                    onTap: () => onSelected(i),
                                    borderRadius: BorderRadius.circular(14),
                                    child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                            vertical: 2),
                                        child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                  width: 52,
                                                  height: 32,
                                                  decoration: BoxDecoration(
                                                      gradient: selected == i
                                                          ? homeOrangeGradient
                                                          : null,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              14)),
                                                  child: HomeIcon(icons[i],
                                                      size: 24,
                                                      color: selected == i
                                                          ? HomeColors.ink
                                                          : const Color(
                                                              0xFF92929C))),
                                              const SizedBox(height: 6),
                                              Text(labels[i],
                                                  textAlign: TextAlign.center,
                                                  style: homeText(c,
                                                      size: 10,
                                                      weight: selected == i
                                                          ? FontWeight.w700
                                                          : FontWeight.w400,
                                                      color: selected == i
                                                          ? Colors.white
                                                          : const Color(
                                                              0xFF92929C))),
                                            ])),
                                  )))),
                    )),
              ))),
    );
  }
}

/// Mask only the outer corners, preserving the single shared gradient beneath.
class _HomeHeroCorners extends CustomPainter {
  final Color background;
  const _HomeHeroCorners(this.background);
  @override
  void paint(Canvas canvas, Size size) {
    final bounds = Offset.zero & size;
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(bounds)
      ..addRRect(const BorderRadius.vertical(bottom: Radius.circular(26))
          .toRRect(bounds));
    canvas.drawPath(outside, Paint()..color = background);
  }

  @override
  bool shouldRepaint(covariant _HomeHeroCorners oldDelegate) =>
      oldDelegate.background != background;
}
