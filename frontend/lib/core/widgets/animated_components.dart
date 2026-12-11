import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/kprit_theme.dart';

String formatKpritDate(DateTime dt) => DateFormat('dd MMM yyyy').format(dt);
String formatKpritTime(DateTime dt) => DateFormat('hh:mm a').format(dt);
String formatKpritDateTime(DateTime dt) => '${formatKpritDate(dt)} • ${formatKpritTime(dt)}';

class KpritPressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final BorderRadius? borderRadius;

  const KpritPressable({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.97,
    this.borderRadius,
  });

  @override
  State<KpritPressable> createState() => _KpritPressableState();
}

class _KpritPressableState extends State<KpritPressable> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => setState(() => _pressed = true),
      onTapUp: widget.onTap == null ? null : (_) => setState(() => _pressed = false),
      onTapCancel: widget.onTap == null ? null : () => setState(() => _pressed = false),
      onTap: widget.onTap,
      child: AnimatedScale(
        scale: (_pressed && !reduceMotion) ? widget.pressedScale : 1.0,
        duration: reduceMotion ? Duration.zero : KpritMotion.stateChange,
        curve: Curves.easeOut,
        child: widget.child,
      ),
    );
  }
}

class StaggeredFadeSlide extends StatefulWidget {
  final Widget child;
  final int index;
  final Duration baseDelay;

  const StaggeredFadeSlide({
    super.key,
    required this.child,
    this.index = 0,
    this.baseDelay = const Duration(milliseconds: 45),
  });

  @override
  State<StaggeredFadeSlide> createState() => _StaggeredFadeSlideState();
}

class _StaggeredFadeSlideState extends State<StaggeredFadeSlide> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: KpritMotion.surfaceEnter,
    );
    _opacity = CurvedAnimation(parent: _controller, curve: KpritMotion.decelerate);
    _slide = Tween<Offset>(begin: const Offset(0, 0.05), end: Offset.zero)
        .animate(CurvedAnimation(parent: _controller, curve: KpritMotion.decelerate));

    final delayMs = (widget.index.clamp(0, 8)) * widget.baseDelay.inMilliseconds;
    Future.delayed(Duration(milliseconds: delayMs), () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}

class AnimatedStatCounter extends StatelessWidget {
  final int value;
  final TextStyle style;

  const AnimatedStatCounter({
    super.key,
    required this.value,
    required this.style,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) {
      return Text('$value', style: style);
    }
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: value),
      duration: const Duration(milliseconds: 650),
      curve: KpritMotion.decelerate,
      builder: (context, val, _) => Text('$val', style: style),
    );
  }
}

class ShimmerBox extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const ShimmerBox({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 12,
  });

  @override
  State<ShimmerBox> createState() => _ShimmerBoxState();
}

class _ShimmerBoxState extends State<ShimmerBox> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    if (reduce) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: KpritColors.surfaceContainer,
          borderRadius: BorderRadius.circular(widget.borderRadius),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final color = Color.lerp(
          KpritColors.surfaceLow,
          KpritColors.surfaceHigh,
          _controller.value,
        );
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(widget.borderRadius),
          ),
        );
      },
    );
  }
}

class ShimmerCardList extends StatelessWidget {
  final int count;
  const ShimmerCardList({super.key, this.count = 3});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: List.generate(
        count,
        (i) => const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: ShimmerBox(height: 112, borderRadius: 16),
        ),
      ),
    );
  }
}

class AnimatedNotificationBadge extends StatelessWidget {
  final int count;
  final VoidCallback onTap;
  final Color iconColor;
  final Color backgroundColor;

  const AnimatedNotificationBadge({
    super.key,
    required this.count,
    required this.onTap,
    this.iconColor = Colors.white,
    this.backgroundColor = const Color(0x1AFFFFFF),
  });

  @override
  Widget build(BuildContext context) {
    return KpritPressable(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: backgroundColor,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.notifications_outlined, color: iconColor, size: 22),
          ),
          if (count > 0)
            Positioned(
              right: 2,
              top: 2,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.7, end: 1.0),
                duration: const Duration(milliseconds: 300),
                curve: Curves.elasticOut,
                builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                  decoration: BoxDecoration(
                    color: KpritColors.orangeBright,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: KpritColors.navy, width: 1.5),
                  ),
                  child: Text(
                    count > 99 ? '99+' : '$count',
                    textAlign: TextAlign.center,
                    style: KpritTypography.body(10, weight: FontWeight.w700, color: Colors.white),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class KpritStateCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool isError;

  const KpritStateCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
    this.isError = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: isError ? KpritColors.errorContainer : KpritColors.surfaceLow,
                shape: BoxShape.circle,
              ),
              child: Icon(
                icon,
                color: isError ? KpritColors.error : KpritColors.navy,
                size: 26,
              ),
            ),
            const SizedBox(height: 12),
            Text(title, style: KpritTypography.heading(16), textAlign: TextAlign.center),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: KpritTypography.body(13, color: KpritColors.onSurfaceVariant),
              textAlign: TextAlign.center,
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 14),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(backgroundColor: KpritColors.royalBlue),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class KpritCategoryChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const KpritCategoryChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    return KpritPressable(
      onTap: onTap,
      pressedScale: 0.95,
      child: AnimatedContainer(
        duration: reduce ? Duration.zero : KpritMotion.stateChange,
        curve: Curves.easeOut,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? KpritColors.navy : KpritColors.surfaceCard,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: selected ? KpritColors.navy : KpritColors.outlineVariant,
          ),
        ),
        child: Text(
          label,
          style: KpritTypography.body(
            12,
            weight: FontWeight.w600,
            color: selected ? Colors.white : KpritColors.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}
