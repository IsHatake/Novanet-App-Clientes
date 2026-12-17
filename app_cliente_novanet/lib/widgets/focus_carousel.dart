import 'dart:math' as math;
import 'dart:ui' show ImageFilter, lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../screens/productos/productos_icons.dart';
import '../screens/productos/productos_ui.dart';

/// Builds one card; [collapse] is 0 for the focused card and 1 for the
/// blurred neighbors (use it with [CollapsiblePeek] to hide content).
typedef FocusCarouselBuilder = Widget Function(
    BuildContext context, int index, double collapse);

/// Carousel with the selected card in focus and the neighbors smaller,
/// blurred and faded behind it. Swipe, arrows or a tap on a neighbor change
/// the card. Used by Mis servicios and by the services on the home screen.
class FocusCarousel extends StatefulWidget {
  final int itemCount;
  final FocusCarouselBuilder itemBuilder;

  /// Width of the focused card relative to the carousel.
  final double cardFraction;
  final String hint;
  final String previousLabel;
  final String nextLabel;
  final String positionLabel;
  const FocusCarousel({
    Key? key,
    required this.itemCount,
    required this.itemBuilder,
    this.cardFraction = 0.79,
    this.hint = 'Desliza para explorar tus servicios',
    this.previousLabel = 'Servicio anterior',
    this.nextLabel = 'Servicio siguiente',
    this.positionLabel = 'Servicio',
  }) : super(key: key);

  @override
  State<FocusCarousel> createState() => _FocusCarouselState();
}

class _FocusCarouselState extends State<FocusCarousel>
    with SingleTickerProviderStateMixin {
  /// Width of the focused card relative to the carousel (276 of 350).
  double get _cardFraction => widget.cardFraction;

  /// Horizontal offset of a neighbor's center (49 of 350).
  static const _neighborShift = 0.14;

  late final AnimationController _anim;
  Animation<double>? _tween;
  double _page = 0;
  double _width = 350;

  int get _count => widget.itemCount;
  int get _current => _page.round().clamp(0, math.max(0, _count - 1)).toInt();

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 320))
      ..addListener(() {
        if (_tween != null) setState(() => _page = _tween!.value);
      });
  }

  @override
  void didUpdateWidget(covariant FocusCarousel old) {
    super.didUpdateWidget(old);
    if (_page > _count - 1) _page = math.max(0, _count - 1).toDouble();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _goTo(int index) {
    final target = index.clamp(0, _count - 1).toDouble();
    _tween = Tween<double>(begin: _page, end: target)
        .animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward(from: 0);
  }

  void _onDragUpdate(DragUpdateDetails d) {
    _anim.stop();
    final travel = _width * _cardFraction;
    setState(() {
      _page -= d.primaryDelta! / travel;
      // Resist past the first and last service.
      if (_page < 0) _page = math.max(-0.25, _page * 0.5);
      if (_page > _count - 1) {
        _page =
            math.min(_count - 0.75, _count - 1 + (_page - _count + 1) * 0.5);
      }
    });
  }

  void _onDragEnd(DragEndDetails d) {
    final v = d.primaryVelocity ?? 0;
    var target = _page.round();
    if (v.abs() > 300) {
      target = v < 0 ? _page.floor() + 1 : _page.ceil() - 1;
    }
    _goTo(target);
  }

  @override
  Widget build(BuildContext context) {
    final c = PColors.of(context);
    if (_count == 0) return const SizedBox.shrink();
    if (_count == 1) return widget.itemBuilder(context, 0, 0);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        _width = box.maxWidth;
        final cardWidth = _width * _cardFraction;
        final indexes = [
          for (int i = 0; i < _count; i++)
            if ((i - _page).abs() < 1.6) i
        ]..sort((a, b) => (b - _page).abs().compareTo((a - _page).abs()));
        return GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragUpdate: _onDragUpdate,
          onHorizontalDragEnd: _onDragEnd,
          child: Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 4),
            child: Stack(alignment: Alignment.topCenter, children: [
              for (final i in indexes) _card(i, cardWidth),
            ]),
          ),
        );
      }),
      const SizedBox(height: 12),
      Row(children: [
        _arrow(PIcons.chevronLeft, widget.previousLabel,
            _current > 0 ? () => _goTo(_current - 1) : null),
        Expanded(
          child: Semantics(
            label: '${widget.positionLabel} ${_current + 1} de $_count',
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (int i = 0; i < _count; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _current ? 22 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                      color: i == _current ? PColors.orange : c.border,
                      borderRadius: BorderRadius.circular(3)),
                ),
            ]),
          ),
        ),
        _arrow(PIcons.chevronRight, widget.nextLabel,
            _current < _count - 1 ? () => _goTo(_current + 1) : null),
      ]),
      const SizedBox(height: 12),
      Text(widget.hint,
          textAlign: TextAlign.center, style: pText(c.muted, size: 11)),
    ]);
  }

  Widget _card(int i, double cardWidth) {
    final d = i - _page;
    final t = d.abs().clamp(0.0, 1.0).toDouble();
    final focused = d.abs() < 0.5;
    Widget card = SizedBox(
      width: cardWidth,
      child: widget.itemBuilder(context, i, t),
    );
    if (t > 0.01) {
      card = ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 1.5 * t, sigmaY: 1.5 * t),
          child: card);
    }
    if (!focused) {
      card = GestureDetector(
        onTap: () => _goTo(i),
        child: AbsorbPointer(child: card),
      );
    }
    return Transform.translate(
      offset: Offset(
          d.sign * t * _width * _neighborShift +
              (d.abs() > 1 ? d.sign * (d.abs() - 1) * 40 : 0),
          30 * t),
      child: Transform.scale(
        scale: 1 - 0.12 * t,
        alignment: Alignment.topCenter,
        child: Opacity(
            opacity: (1 - 0.52 * t) * (d.abs() > 1 ? (1.6 - d.abs()) / 0.6 : 1),
            child: card),
      ),
    );
  }

  Widget _arrow(String icon, String label, VoidCallback? onTap) {
    final c = PColors.of(context);
    return Semantics(
      button: true,
      label: label,
      child: Material(
        color: c.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
                child: ProductIcon(icon,
                    size: 18,
                    color:
                        onTap == null ? c.muted.withOpacity(0.5) : c.accent)),
          ),
        ),
      ),
    );
  }
}

/// Shows its child whole when [collapse] is 0 and only the top
/// [collapsedHeight] pixels (fading out at the bottom) when it is 1.
class CollapsiblePeek extends StatelessWidget {
  final double collapsedHeight;
  final double collapse;
  final Widget child;
  const CollapsiblePeek(
      {Key? key,
      required this.collapsedHeight,
      required this.collapse,
      required this.child})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    final box = _PeekBox(
        collapsedHeight: collapsedHeight, collapse: collapse, child: child);
    if (collapse <= 0.01) return box;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (bounds) {
        final fade =
            bounds.height <= 0 ? 0.0 : (40 / bounds.height).clamp(0.0, 1.0);
        return LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: [1 - fade, 1],
          colors: [Colors.white, Colors.white.withOpacity(1 - collapse)],
        ).createShader(bounds);
      },
      child: box,
    );
  }
}

class _PeekBox extends SingleChildRenderObjectWidget {
  final double collapsedHeight;
  final double collapse;
  const _PeekBox(
      {Key? key,
      required this.collapsedHeight,
      required this.collapse,
      required Widget child})
      : super(key: key, child: child);

  @override
  _RenderPeek createRenderObject(BuildContext context) =>
      _RenderPeek(collapsedHeight, collapse);

  @override
  void updateRenderObject(BuildContext context, _RenderPeek renderObject) {
    renderObject
      ..collapsedHeight = collapsedHeight
      ..collapse = collapse;
  }
}

class _RenderPeek extends RenderProxyBox {
  _RenderPeek(this._collapsedHeight, this._collapse);

  double _collapsedHeight;
  set collapsedHeight(double v) {
    if (v == _collapsedHeight) return;
    _collapsedHeight = v;
    markNeedsLayout();
  }

  double _collapse;
  set collapse(double v) {
    if (v == _collapse) return;
    _collapse = v;
    markNeedsLayout();
  }

  bool _clipped = false;

  @override
  void performLayout() {
    final c = child;
    if (c == null) {
      size = constraints.smallest;
      return;
    }
    c.layout(constraints.copyWith(minHeight: 0, maxHeight: double.infinity),
        parentUsesSize: true);
    final full = c.size.height;
    final height = lerpDouble(
        full, math.min(full, _collapsedHeight), _collapse.clamp(0.0, 1.0))!;
    size = constraints.constrain(Size(c.size.width, height));
    _clipped = size.height < full - 0.5;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_clipped) return super.paint(context, offset);
    context.pushClipRect(
        needsCompositing, offset, Offset.zero & size, super.paint);
  }
}
