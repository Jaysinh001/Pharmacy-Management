import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/app_theme.dart';

// =============================================================================
// Motion & Architectural Design Primitives
// Implements the 10 core design principles:
//   1. Growing Cards       -> GrowingCard
//   2. Shrinking Headline  -> ShrinkingHeadlineScaffold
//   3. Drawn Underline     -> DrawnUnderline
//   4. Button a Tick       -> TickActionButton / TickButtonController
//   5. Gallery Stretch     -> GalleryStretchStrip / GalleryStretchItem
//   6. Soft Shake          -> SoftShake / SoftShakeController
//   7. Tab Glide           -> GlidingTabBar / GlidingTabItem
//   8. Grey Shapes         -> GreyShapesBackdrop / GreyShapesSkeleton
//   9. Page Slide          -> PageSlideSwitcher
//  10. Curtain             -> CurtainReveal / showCurtainSheet
// =============================================================================

/// 1. GROWING CARDS:
/// Staggered entrance expansion + subtle hover growth + optional expandable detail drawer.
class GrowingCard extends StatefulWidget {
  final Widget child;
  final Widget? expandedChild;
  final VoidCallback? onTap;
  final int staggerIndex;
  final EdgeInsetsGeometry padding;
  final Color? backgroundColor;
  final Color? borderColor;
  final double borderRadius;
  final bool highlight;
  final bool animateEntrance;

  const GrowingCard({
    super.key,
    required this.child,
    this.expandedChild,
    this.onTap,
    this.staggerIndex = 0,
    this.padding = const EdgeInsets.all(18),
    this.backgroundColor,
    this.borderColor,
    this.borderRadius = 16,
    this.highlight = false,
    this.animateEntrance = true,
  });

  @override
  State<GrowingCard> createState() => _GrowingCardState();
}

class _GrowingCardState extends State<GrowingCard>
    with SingleTickerProviderStateMixin {
  AnimationController? _enterCtrl;
  Animation<double>? _scaleAnim;
  Animation<double>? _fadeAnim;
  bool _hovered = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    if (widget.animateEntrance) {
      final ctrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 340),
      );
      _enterCtrl = ctrl;
      _scaleAnim = Tween<double>(begin: 0.96, end: 1.0).animate(
        CurvedAnimation(parent: ctrl, curve: Curves.easeOutCubic),
      );
      _fadeAnim = CurvedAnimation(parent: ctrl, curve: Curves.easeOut);

      final delayMs = (widget.staggerIndex * 35).clamp(0, 210);
      if (delayMs == 0) {
        ctrl.forward();
      } else {
        Future.delayed(Duration(milliseconds: delayMs), () {
          if (mounted) ctrl.forward();
        });
      }
    }
  }

  @override
  void dispose() {
    _enterCtrl?.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.expandedChild != null) {
      setState(() => _expanded = !_expanded);
    }
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.pharmacyColors;
    final effectiveBorder = widget.borderColor ??
        (widget.highlight
            ? tokens.danger.withValues(alpha: 0.45)
            : (_hovered ? scheme.primary.withValues(alpha: 0.42) : tokens.borderSubtle));
    final effectiveBg = widget.backgroundColor ??
        (widget.highlight ? tokens.dangerSoft.withValues(alpha: 0.35) : Colors.white);

    final interactive = widget.onTap != null || widget.expandedChild != null;

    Widget cardBody = Padding(
      padding: widget.padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          widget.child,
          if (widget.expandedChild != null)
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: _expanded
                  ? Padding(
                      padding: const EdgeInsets.only(top: 14),
                      child: widget.expandedChild,
                    )
                  : const SizedBox.shrink(),
            ),
        ],
      ),
    );

    if (!interactive) {
      cardBody = Container(
        decoration: BoxDecoration(
          color: effectiveBg,
          borderRadius: BorderRadius.circular(widget.borderRadius),
          border: Border.all(
            color: effectiveBorder,
            width: widget.highlight ? 1.3 : 1.0,
          ),
        ),
        child: cardBody,
      );
    } else {
      cardBody = MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedScale(
          scale: _hovered ? 1.012 : 1.0,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            decoration: BoxDecoration(
              color: effectiveBg,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(
                color: effectiveBorder,
                width: _hovered || widget.highlight ? 1.3 : 1.0,
              ),
              boxShadow: _hovered
                  ? [
                      BoxShadow(
                        color: scheme.primary.withValues(alpha: 0.08),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ]
                  : null,
            ),
            child: Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: InkWell(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                onTap: _handleTap,
                child: cardBody,
              ),
            ),
          ),
        ),
      );
    }

    if (!widget.animateEntrance || _fadeAnim == null || _scaleAnim == null) {
      return cardBody;
    }

    return FadeTransition(
      opacity: _fadeAnim!,
      child: ScaleTransition(
        scale: _scaleAnim!,
        child: cardBody,
      ),
    );
  }
}

/// 2. SHRINKING HEADLINE:
/// Scroll-linked sticky page header whose title smoothly shrinks (28 -> 19) and
/// subtitle fades out as content scrolls beneath it.
class ShrinkingHeadlineScaffold extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Widget? badge;
  final List<Widget> actions;
  final Widget? pinnedToolbar;
  final List<Widget> slivers;
  final Widget? body;
  final EdgeInsetsGeometry padding;

  const ShrinkingHeadlineScaffold({
    super.key,
    required this.title,
    this.subtitle,
    this.badge,
    this.actions = const [],
    this.pinnedToolbar,
    this.slivers = const [],
    this.body,
    this.padding = const EdgeInsets.fromLTRB(24, 16, 24, 32),
  }) : assert(body != null || slivers.length > 0,
            'Provide either body or slivers.');

  @override
  State<ShrinkingHeadlineScaffold> createState() =>
      _ShrinkingHeadlineScaffoldState();
}

class _ShrinkingHeadlineScaffoldState extends State<ShrinkingHeadlineScaffold> {
  final ScrollController _scrollCtrl = ScrollController();
  final ValueNotifier<double> _collapseNotifier = ValueNotifier<double>(0.0);

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    final next = (_scrollCtrl.offset / 72.0).clamp(0.0, 1.0);
    if ((next - _collapseNotifier.value).abs() > 0.01) {
      _collapseNotifier.value = next;
    }
  }

  @override
  void dispose() {
    _scrollCtrl.removeListener(_onScroll);
    _scrollCtrl.dispose();
    _collapseNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final isNarrow = width < 620;
    final hPad = isNarrow ? 16.0 : 24.0;
    final bodyPad = isNarrow
        ? const EdgeInsets.fromLTRB(16, 14, 16, 28)
        : widget.padding;

    final scrollView = widget.body != null
        ? SingleChildScrollView(
            controller: _scrollCtrl,
            padding: bodyPad,
            child: widget.body,
          )
        : CustomScrollView(
            controller: _scrollCtrl,
            slivers: widget.slivers,
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ValueListenableBuilder<double>(
          valueListenable: _collapseNotifier,
          builder: (context, collapseT, _) {
            final titleSize = lerpDouble(27, 19, collapseT)!;
            final headerPadV = lerpDouble(18, 11, collapseT)!;
            final subtitleOpacity = (1.0 - collapseT * 1.8).clamp(0.0, 1.0);

            final headingBlock = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        widget.title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: titleSize,
                          fontWeight: FontWeight.w800,
                          letterSpacing: lerpDouble(-0.6, -0.2, collapseT),
                          color: tokens.inkPrimary,
                          height: 1.15,
                        ),
                      ),
                    ),
                    if (widget.badge != null) ...[
                      const SizedBox(width: 10),
                      widget.badge!,
                    ],
                  ],
                ),
                if (widget.subtitle != null && subtitleOpacity > 0.02)
                  ClipRect(
                    child: Align(
                      alignment: Alignment.topLeft,
                      heightFactor: (1.0 - collapseT).clamp(0.0, 1.0),
                      child: Opacity(
                        opacity: subtitleOpacity,
                        child: Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Row(
                            children: [
                              Container(
                                width: 18,
                                height: 2.5,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: scheme.primary,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              Flexible(
                                child: Text(
                                  widget.subtitle!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    color: tokens.inkSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            );

            return Container(
              decoration: BoxDecoration(
                color: collapseT > 0.15 ? Colors.white : tokens.canvas,
                border: Border(
                  bottom: BorderSide(
                    color: collapseT > 0.15
                        ? tokens.borderSubtle
                        : Colors.transparent,
                  ),
                ),
              ),
              padding:
                  EdgeInsets.symmetric(horizontal: hPad, vertical: headerPadV),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  if (constraints.maxWidth < 620) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        headingBlock,
                        if (widget.actions.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: widget.actions,
                          ),
                        ],
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: headingBlock),
                      if (widget.actions.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: constraints.maxWidth * 0.48,
                          ),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.end,
                            children: widget.actions,
                          ),
                        ),
                      ],
                    ],
                  );
                },
              ),
            );
          },
        ),
        if (widget.pinnedToolbar != null)
          Container(
            color: tokens.canvas,
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 12),
            child: widget.pinnedToolbar,
          ),
        Expanded(child: scrollView),
      ],
    );
  }
}

/// 3. DRAWN UNDERLINE:
/// Draws a smooth stroke underline from left to right underneath a heading or link.
class DrawnUnderline extends StatefulWidget {
  final Widget child;
  final bool active;
  final Color? color;
  final double thickness;
  final double gap;
  final VoidCallback? onTap;

  const DrawnUnderline({
    super.key,
    required this.child,
    this.active = true,
    this.color,
    this.thickness = 2.5,
    this.gap = 4,
    this.onTap,
  });

  @override
  State<DrawnUnderline> createState() => _DrawnUnderlineState();
}

class _DrawnUnderlineState extends State<DrawnUnderline>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
      value: widget.active ? 0.0 : 0.0,
    );
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void didUpdateWidget(covariant DrawnUnderline oldWidget) {
    super.didUpdateWidget(oldWidget);
    final shouldDraw = widget.active || _hovered;
    if (shouldDraw && _ctrl.status != AnimationStatus.completed) {
      _ctrl.forward();
    } else if (!shouldDraw && _ctrl.status != AnimationStatus.dismissed) {
      _ctrl.reverse();
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _setHover(bool v) {
    setState(() => _hovered = v);
    final shouldDraw = widget.active || v;
    if (shouldDraw) {
      _ctrl.forward();
    } else {
      _ctrl.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final lineColor = widget.color ?? Theme.of(context).colorScheme.primary;
    final content = MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => _setHover(true),
      onExit: (_) => _setHover(false),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: widget.gap + widget.thickness + 1),
            child: widget.child,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final t = Curves.easeOutCubic.transform(_ctrl.value);
                return CustomPaint(
                  painter: _DrawnUnderlinePainter(
                    progress: t,
                    color: lineColor,
                    thickness: widget.thickness,
                  ),
                  child: SizedBox(height: widget.thickness + 1),
                );
              },
            ),
          ),
        ],
      ),
    );

    if (widget.onTap != null) {
      return GestureDetector(onTap: widget.onTap, child: content);
    }
    return content;
  }
}

class _DrawnUnderlinePainter extends CustomPainter {
  final double progress;
  final Color color;
  final double thickness;

  _DrawnUnderlinePainter({
    required this.progress,
    required this.color,
    required this.thickness,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.001) return;
    final paint = Paint()
      ..color = color
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final endX = size.width * progress;
    final y = size.height / 2;
    canvas.drawLine(Offset(0, y), Offset(endX, y), paint);
  }

  @override
  bool shouldRepaint(covariant _DrawnUnderlinePainter old) =>
      old.progress != progress || old.color != color || old.thickness != thickness;
}

/// 4. BUTTON A TICK:
/// Action button that transitions smoothly from idle -> loading -> animated drawn checkmark ✓.
class TickActionButton extends StatefulWidget {
  final String label;
  final String? loadingLabel;
  final String? successLabel;
  final IconData icon;
  final Future<bool> Function()? onPressed;
  final bool outlined;
  final Color? backgroundColor;

  const TickActionButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.loadingLabel,
    this.successLabel,
    this.outlined = false,
    this.backgroundColor,
  });

  @override
  State<TickActionButton> createState() => _TickActionButtonState();
}

enum _TickBtnState { idle, loading, ticked }

class _TickActionButtonState extends State<TickActionButton>
    with SingleTickerProviderStateMixin {
  _TickBtnState _state = _TickBtnState.idle;
  late final AnimationController _tickCtrl;

  @override
  void initState() {
    super.initState();
    _tickCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 380),
    );
  }

  @override
  void dispose() {
    _tickCtrl.dispose();
    super.dispose();
  }

  Future<void> _handlePress() async {
    if (widget.onPressed == null || _state != _TickBtnState.idle) return;
    setState(() => _state = _TickBtnState.loading);
    bool ok = false;
    try {
      ok = await widget.onPressed!();
    } finally {
      if (mounted) {
        if (ok) {
          setState(() => _state = _TickBtnState.ticked);
          _tickCtrl.forward(from: 0.0);
          await Future.delayed(const Duration(milliseconds: 1400));
          if (mounted) {
            setState(() => _state = _TickBtnState.idle);
          }
        } else {
          setState(() => _state = _TickBtnState.idle);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = context.pharmacyColors;

    final Widget leadingIcon = switch (_state) {
      _TickBtnState.idle => Icon(widget.icon, size: 18),
      _TickBtnState.loading => SizedBox(
          width: 17,
          height: 17,
          child: CircularProgressIndicator(
            strokeWidth: 2.1,
            color: widget.outlined ? scheme.primary : Colors.white,
          ),
        ),
      _TickBtnState.ticked => AnimatedBuilder(
          animation: _tickCtrl,
          builder: (_, _) => CustomPaint(
            size: const Size(18, 18),
            painter: _TickCheckPainter(
              progress: Curves.easeOutBack.transform(_tickCtrl.value).clamp(0.0, 1.0),
              color: widget.outlined ? tokens.success : Colors.white,
            ),
          ),
        ),
    };

    final text = switch (_state) {
      _TickBtnState.idle => widget.label,
      _TickBtnState.loading => widget.loadingLabel ?? 'Working…',
      _TickBtnState.ticked => widget.successLabel ?? 'Done',
    };

    final child = AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutCubic,
      child: Row(
        key: ValueKey(_state),
        mainAxisSize: MainAxisSize.min,
        children: [
          leadingIcon,
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );

    if (widget.outlined) {
      return OutlinedButton(
        onPressed: widget.onPressed == null ? null : _handlePress,
        style: OutlinedButton.styleFrom(
          foregroundColor:
              _state == _TickBtnState.ticked ? tokens.success : scheme.primary,
          side: BorderSide(
            color: _state == _TickBtnState.ticked
                ? tokens.success
                : tokens.borderSubtle,
          ),
        ),
        child: child,
      );
    }

    return FilledButton(
      onPressed: widget.onPressed == null ? null : _handlePress,
      style: FilledButton.styleFrom(
        backgroundColor: _state == _TickBtnState.ticked
            ? tokens.success
            : widget.backgroundColor,
      ),
      child: child,
    );
  }
}

class _TickCheckPainter extends CustomPainter {
  final double progress;
  final Color color;

  _TickCheckPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final p1 = Offset(size.width * 0.16, size.height * 0.54);
    final p2 = Offset(size.width * 0.42, size.height * 0.78);
    final p3 = Offset(size.width * 0.85, size.height * 0.25);

    final path = Path()..moveTo(p1.dx, p1.dy);
    if (progress < 0.45) {
      final t = (progress / 0.45).clamp(0.0, 1.0);
      path.lineTo(
        lerpDouble(p1.dx, p2.dx, t)!,
        lerpDouble(p1.dy, p2.dy, t)!,
      );
    } else {
      path.lineTo(p2.dx, p2.dy);
      final t = ((progress - 0.45) / 0.55).clamp(0.0, 1.0);
      path.lineTo(
        lerpDouble(p2.dx, p3.dx, t)!,
        lerpDouble(p2.dy, p3.dy, t)!,
      );
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _TickCheckPainter old) =>
      old.progress != progress || old.color != color;
}

/// 5. GALLERY STRETCH:
/// Horizontal interactive card gallery where the hovered/focused card stretches smoothly
/// while sibling cards gently compress to keep total layout crisp.
class GalleryStretchItem {
  final String title;
  final String subtitle;
  final String metric;
  final IconData icon;
  final Color? accentColor;
  final VoidCallback onTap;

  const GalleryStretchItem({
    required this.title,
    required this.subtitle,
    required this.metric,
    required this.icon,
    required this.onTap,
    this.accentColor,
  });
}

class GalleryStretchStrip extends StatefulWidget {
  final List<GalleryStretchItem> items;
  final double height;

  const GalleryStretchStrip({
    super.key,
    required this.items,
    this.height = 136,
  });

  @override
  State<GalleryStretchStrip> createState() => _GalleryStretchStripState();
}

class _GalleryStretchStripState extends State<GalleryStretchStrip> {
  int _activeIndex = 0;

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          final cols = constraints.maxWidth < 460 ? 1 : 2;
          final cardW = cols == 1
              ? constraints.maxWidth
              : (constraints.maxWidth - 12) / 2;
          return Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (var i = 0; i < widget.items.length; i++)
                SizedBox(
                  width: cardW,
                  child: GrowingCard(
                    staggerIndex: i,
                    onTap: widget.items[i].onTap,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          widget.items[i].icon,
                          color: widget.items[i].accentColor ?? scheme.primary,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.items[i].title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.items[i].metric,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: tokens.inkSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        }

        final totalWidth = constraints.maxWidth;
        final gap = 12.0;
        final n = widget.items.length;
        final available = totalWidth - gap * (n - 1);
        final weights = List.generate(
          n,
          (i) => i == _activeIndex ? 1.85 : 1.0,
        );
        final weightSum = weights.fold<double>(0, (a, b) => a + b);

        return SizedBox(
          height: widget.height,
          child: Row(
            children: [
              for (var i = 0; i < n; i++) ...[
                if (i > 0) SizedBox(width: gap),
                Builder(
                  builder: (context) {
                    final item = widget.items[i];
                    final isActive = i == _activeIndex;
                    final itemWidth = available * (weights[i] / weightSum);
                    final accent = item.accentColor ?? scheme.primary;

                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      onEnter: (_) => setState(() => _activeIndex = i),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        curve: Curves.easeOutCubic,
                        width: itemWidth,
                        height: widget.height,
                        decoration: BoxDecoration(
                          color: isActive
                              ? accent.withValues(alpha: 0.06)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isActive
                                ? accent.withValues(alpha: 0.45)
                                : tokens.borderSubtle,
                            width: isActive ? 1.4 : 1.0,
                          ),
                        ),
                        child: Material(
                          color: Colors.transparent,
                          borderRadius: BorderRadius.circular(16),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: item.onTap,
                            child: Padding(
                              padding: const EdgeInsets.all(15),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(7),
                                        decoration: BoxDecoration(
                                          color: accent.withValues(alpha: 0.12),
                                          borderRadius:
                                              BorderRadius.circular(10),
                                        ),
                                        child: Icon(item.icon,
                                            size: 18, color: accent),
                                      ),
                                      const Spacer(),
                                      Icon(
                                        Icons.arrow_forward_rounded,
                                        size: 18,
                                        color: isActive
                                            ? accent
                                            : accent.withValues(alpha: 0.45),
                                      ),
                                    ],
                                  ),
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14.5,
                                          color: tokens.inkPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        isActive ? item.subtitle : item.metric,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          color: isActive
                                              ? accent
                                              : tokens.inkSecondary,
                                          fontWeight: isActive
                                              ? FontWeight.w600
                                              : FontWeight.w400,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 6. SOFT SHAKE:
/// Gentle damped horizontal shake on error, validation failure, or unknown scan.
class SoftShakeController extends ChangeNotifier {
  int _triggerCount = 0;
  int get triggerCount => _triggerCount;

  void shake() {
    _triggerCount++;
    notifyListeners();
  }
}

class SoftShake extends StatefulWidget {
  final SoftShakeController controller;
  final Widget child;
  final double amplitude;

  const SoftShake({
    super.key,
    required this.controller,
    required this.child,
    this.amplitude = 9.0,
  });

  @override
  State<SoftShake> createState() => _SoftShakeState();
}

class _SoftShakeState extends State<SoftShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  int _lastTrigger = 0;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _lastTrigger = widget.controller.triggerCount;
    widget.controller.addListener(_onControllerChanged);
  }

  void _onControllerChanged() {
    if (widget.controller.triggerCount != _lastTrigger) {
      _lastTrigger = widget.controller.triggerCount;
      _anim.forward(from: 0.0);
    }
  }

  @override
  void didUpdateWidget(covariant SoftShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      _lastTrigger = widget.controller.triggerCount;
      widget.controller.addListener(_onControllerChanged);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        final t = _anim.value;
        final dx = t == 0 || t == 1
            ? 0.0
            : math.sin(t * math.pi * 5.0) * (1.0 - t) * widget.amplitude;
        return Transform.translate(
          offset: Offset(dx, 0),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// 7. TAB GLIDE:
/// Gliding capsule/pill segmented tab bar where the active indicator slides smoothly.
class GlidingTabItem<T> {
  final T value;
  final String label;
  final IconData? icon;
  final int? badgeCount;

  const GlidingTabItem({
    required this.value,
    required this.label,
    this.icon,
    this.badgeCount,
  });
}

class GlidingTabBar<T> extends StatelessWidget {
  final List<GlidingTabItem<T>> items;
  final T selectedValue;
  final ValueChanged<T> onChanged;
  final bool expand;

  const GlidingTabBar({
    super.key,
    required this.items,
    required this.selectedValue,
    required this.onChanged,
    this.expand = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    final scheme = Theme.of(context).colorScheme;
    final selectedIdx = items.indexWhere((e) => e.value == selectedValue);
    final safeIdx = selectedIdx == -1 ? 0 : selectedIdx;

    Widget buildCompactWrapBar() {
      return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: tokens.surfaceSubtle,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: tokens.borderSubtle),
        ),
        child: Wrap(
          spacing: 4,
          runSpacing: 4,
          children: [
            for (var i = 0; i < items.length; i++)
              _GlidingPillItem(
                item: items[i],
                selected: i == safeIdx,
                primary: scheme.primary,
                onTap: () => onChanged(items[i].value),
              ),
          ],
        ),
      );
    }

    if (!expand) {
      return buildCompactWrapBar();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < items.length * 145) {
          return buildCompactWrapBar();
        }
        final slotW = (constraints.maxWidth - 8) / items.length;
        return Container(
          height: 46,
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: tokens.surfaceSubtle,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: tokens.borderSubtle),
          ),
          child: Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: safeIdx * slotW,
                top: 0,
                bottom: 0,
                width: slotW,
                child: Container(
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => onChanged(items[i].value),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Center(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (items[i].icon != null) ...[
                                  Icon(
                                    items[i].icon,
                                    size: 16,
                                    color: i == safeIdx
                                        ? Colors.white
                                        : tokens.inkSecondary,
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Flexible(
                                  child: Text(
                                    items[i].label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: i == safeIdx
                                          ? Colors.white
                                          : tokens.inkSecondary,
                                    ),
                                  ),
                                ),
                                if (items[i].badgeCount != null &&
                                    items[i].badgeCount! > 0) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: i == safeIdx
                                          ? Colors.white
                                              .withValues(alpha: 0.22)
                                          : tokens.borderSubtle,
                                      borderRadius:
                                          BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      '${items[i].badgeCount}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: i == safeIdx
                                            ? Colors.white
                                            : tokens.inkPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GlidingPillItem<T> extends StatelessWidget {
  final GlidingTabItem<T> item;
  final bool selected;
  final Color primary;
  final VoidCallback onTap;

  const _GlidingPillItem({
    required this.item,
    required this.selected,
    required this.primary,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: primary.withValues(alpha: 0.20),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (item.icon != null) ...[
                Icon(
                  item.icon,
                  size: 16,
                  color: selected ? Colors.white : tokens.inkSecondary,
                ),
                const SizedBox(width: 6),
              ],
              Flexible(
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: selected ? Colors.white : tokens.inkSecondary,
                  ),
                ),
              ),
              if (item.badgeCount != null && item.badgeCount! > 0) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: selected
                        ? Colors.white.withValues(alpha: 0.22)
                        : tokens.borderSubtle,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '${item.badgeCount}',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: selected ? Colors.white : tokens.inkPrimary,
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
}

/// 8. GREY SHAPES:
/// Subtle architectural grey geometric motifs + clean skeleton placeholders.
class GreyShapesBackdrop extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final Color? backgroundColor;

  const GreyShapesBackdrop({
    super.key,
    required this.child,
    this.borderRadius = 16,
    this.backgroundColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return ClipRRect(
      borderRadius: BorderRadius.circular(borderRadius),
      child: Container(
        color: backgroundColor ?? tokens.surfaceSubtle,
        child: Stack(
          children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(
                  painter: _GreyShapesPainter(
                    lightGrey: tokens.greyShapeLight,
                    midGrey: tokens.greyShapeMid,
                  ),
                ),
              ),
            ),
            child,
          ],
        ),
      ),
    );
  }
}

class _GreyShapesPainter extends CustomPainter {
  final Color lightGrey;
  final Color midGrey;

  _GreyShapesPainter({required this.lightGrey, required this.midGrey});

  @override
  void paint(Canvas canvas, Size size) {
    final fill1 = Paint()..color = midGrey.withValues(alpha: 0.55);
    final fill2 = Paint()..color = lightGrey.withValues(alpha: 0.9);
    final stroke = Paint()
      ..color = midGrey
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    // Large architectural circle top-right
    canvas.drawCircle(
      Offset(size.width * 0.90, size.height * 0.14),
      size.shortestSide * 0.28,
      fill1,
    );
    // Concentric grey outline ring
    canvas.drawCircle(
      Offset(size.width * 0.90, size.height * 0.14),
      size.shortestSide * 0.40,
      stroke,
    );
    // Rounded pill bottom-left
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          -24,
          size.height * 0.68,
          size.width * 0.34,
          size.height * 0.48,
        ),
        const Radius.circular(64),
      ),
      fill2,
    );
    // Subtle dot matrix top-left
    for (var row = 0; row < 3; row++) {
      for (var col = 0; col < 5; col++) {
        canvas.drawCircle(
          Offset(20.0 + col * 14, 18.0 + row * 14),
          1.8,
          fill1,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GreyShapesPainter old) => false;
}

class GreyShapesSkeleton extends StatefulWidget {
  final int rows;
  const GreyShapesSkeleton({super.key, this.rows = 4});

  @override
  State<GreyShapesSkeleton> createState() => _GreyShapesSkeletonState();
}

class _GreyShapesSkeletonState extends State<GreyShapesSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.pharmacyColors;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, _) {
        final c = Color.lerp(tokens.greyShapeLight, tokens.greyShapeMid, _pulse.value)!;
        return Column(
          children: [
            for (var i = 0; i < widget.rows; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Container(
                  height: 68,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: tokens.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 12,
                              width: 180,
                              decoration: BoxDecoration(
                                color: c,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Container(
                              height: 10,
                              width: 110,
                              decoration: BoxDecoration(
                                color: c.withValues(alpha: 0.7),
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        height: 26,
                        width: 72,
                        decoration: BoxDecoration(
                          color: c,
                          borderRadius: BorderRadius.circular(99),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// 9. PAGE SLIDE:
/// Directional slide + fade transition when navigating between pages or wizard steps.
class PageSlideSwitcher extends StatelessWidget {
  final int activeIndex;
  final Widget child;
  final Duration duration;

  const PageSlideSwitcher({
    super.key,
    required this.activeIndex,
    required this.child,
    this.duration = const Duration(milliseconds: 210),
  });

  @override
  Widget build(BuildContext context) {
    return _DirectionalSlideContainer(
      index: activeIndex,
      duration: duration,
      child: child,
    );
  }
}

class _DirectionalSlideContainer extends StatefulWidget {
  final int index;
  final Widget child;
  final Duration duration;

  const _DirectionalSlideContainer({
    required this.index,
    required this.child,
    required this.duration,
  });

  @override
  State<_DirectionalSlideContainer> createState() =>
      _DirectionalSlideContainerState();
}

class _DirectionalSlideContainerState extends State<_DirectionalSlideContainer> {
  int _prevIndex = 0;
  int _direction = 1;

  @override
  void didUpdateWidget(covariant _DirectionalSlideContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.index != oldWidget.index) {
      _prevIndex = oldWidget.index;
      _direction = widget.index >= _prevIndex ? 1 : -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: widget.duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      transitionBuilder: (child, animation) {
        final isIncoming = child.key == widget.child.key;
        final beginOffset = isIncoming
            ? Offset(0.05 * _direction, 0)
            : Offset(-0.04 * _direction, 0);
        final slide = Tween<Offset>(
          begin: beginOffset,
          end: Offset.zero,
        ).animate(animation);
        return FadeTransition(
          opacity: animation,
          child: SlideTransition(
            position: slide,
            child: RepaintBoundary(child: child),
          ),
        );
      },
      child: widget.child,
    );
  }
}

/// 10. CURTAIN:
/// (a) CurtainReveal: smooth architectural curtain wipe unveiling content on mount.
class CurtainReveal extends StatefulWidget {
  final Widget child;
  final Color? curtainColor;
  final Duration duration;

  const CurtainReveal({
    super.key,
    required this.child,
    this.curtainColor,
    this.duration = const Duration(milliseconds: 520),
  });

  @override
  State<CurtainReveal> createState() => _CurtainRevealState();
}

class _CurtainRevealState extends State<CurtainReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _curtainSlide;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration);
    _curtainSlide = CurvedAnimation(parent: _ctrl, curve: Curves.easeInOutCubic);
    _ctrl.forward();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final curtainBg = widget.curtainColor ?? Theme.of(context).colorScheme.primary;
    return Stack(
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _curtainSlide,
          builder: (context, _) {
            if (_curtainSlide.value >= 0.999) return const SizedBox.shrink();
            return Positioned.fill(
              child: IgnorePointer(
                child: FractionallySizedBox(
                  alignment: Alignment.topCenter,
                  heightFactor: (1.0 - _curtainSlide.value).clamp(0.0, 1.0),
                  child: Container(
                    decoration: BoxDecoration(
                      color: curtainBg,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.14),
                          blurRadius: 18,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// (b) showCurtainSheet: slides a sleek architectural curtain panel from top-right or top.
Future<T?> showCurtainSheet<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
  double width = 460,
  List<Widget> actions = const [],
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Dismiss $title',
    barrierColor: Colors.black.withValues(alpha: 0.32),
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (ctx, anim, secAnim) {
      final tokens = ctx.pharmacyColors;
      return SafeArea(
        child: Align(
          alignment: Alignment.centerRight,
          child: Material(
            color: Colors.white,
            elevation: 18,
            borderRadius: const BorderRadius.horizontal(
              left: Radius.circular(22),
            ),
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              width: math.min(width, MediaQuery.sizeOf(ctx).width * 0.94),
              height: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.fromLTRB(22, 18, 14, 16),
                    decoration: BoxDecoration(
                      color: tokens.canvas,
                      border: Border(
                        bottom: BorderSide(color: tokens.borderSubtle),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if (subtitle != null) ...[
                                const SizedBox(height: 2),
                                Text(
                                  subtitle,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: tokens.inkSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        ...actions,
                        IconButton(
                          tooltip: 'Close',
                          onPressed: () => Navigator.pop(ctx),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),
                  Expanded(child: builder(ctx)),
                ],
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (ctx, anim, secAnim, child) {
      final slide = Tween<Offset>(
        begin: const Offset(1.0, 0.0),
        end: Offset.zero,
      ).animate(CurvedAnimation(parent: anim, curve: Curves.easeOutCubic));
      return SlideTransition(
        position: slide,
        child: FadeTransition(opacity: anim, child: child),
      );
    },
  );
}
