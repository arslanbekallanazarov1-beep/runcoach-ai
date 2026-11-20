import 'dart:async';

import 'package:flutter/material.dart';
import '../theme/elite_theme.dart';

class AnimatedMetricCard extends StatefulWidget {
  const AnimatedMetricCard({
    required this.value,
    required this.title,
    required this.subtitle,
    required this.icon,
    this.color = EliteColors.stravaOrange,
    this.withGlow = true,
    this.withAnimation = true,
    this.precision = 1,
    super.key,
  });

  final double value;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final bool withGlow;
  final bool withAnimation;
  final int precision;

  @override
  State<AnimatedMetricCard> createState() => _AnimatedMetricCardState();
}

class _AnimatedMetricCardState extends State<AnimatedMetricCard>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  Timer? _startTimer;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    );
    _animation = Tween<double>(begin: 0, end: widget.value)
        .animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    if (widget.withAnimation) {
      _startTimer = Timer(const Duration(milliseconds: 300), () {
        if (mounted) _controller.forward();
      });
    } else {
      _controller.value = 1.0;
    }
  }

  @override
  void dispose() {
    _startTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EliteTheme.buildEliteCard(
      context: context,
      withGlow: widget.withGlow,
      glowColor: widget.color,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [widget.color.withAlpha(100), widget.color.withAlpha(40)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(widget.icon, color: widget.color, size: 24),
              ),
              if (widget.withAnimation)
                AnimatedBuilder(
                  animation: _animation,
                  builder: (context, _) {
                    final displayValue = widget.precision == 0
                        ? _animation.value.round().toString()
                        : _animation.value.toStringAsFixed(widget.precision);
                    return Text(displayValue,
                        style: EliteTypography.metricLarge(context)
                            .copyWith(color: EliteColors.textPrimary, height: 1.0));
                  },
                )
              else
                Text(widget.value.toStringAsFixed(widget.precision),
                    style: EliteTypography.metricLarge(context)
                        .copyWith(color: EliteColors.textPrimary, height: 1.0)),
            ],
          ),
          const SizedBox(height: 12),
          Text(widget.title,
              style: EliteTypography.titleMedium(context)
                  .copyWith(color: EliteColors.textSecondary)),
          const SizedBox(height: 4),
          Text(widget.subtitle,
              style: EliteTypography.bodySmall(context)
                  .copyWith(color: EliteColors.textTertiary)),
        ],
      ),
    );
  }
}
class EliteSectionHeader extends StatelessWidget {
  const EliteSectionHeader({
    required this.title,
    this.actionText,
    this.onAction,
    super.key,
  });

  final String title;
  final String? actionText;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(title,
                style: EliteTypography.headlineSmall(context)
                    .copyWith(color: EliteColors.textPrimary)),
            if (actionText != null && onAction != null)
              TextButton(
                onPressed: onAction,
                child: Text(actionText!,
                    style: EliteTypography.labelMedium(context)
                        .copyWith(color: EliteColors.stravaOrange)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 2,
          width: 60,
          decoration: BoxDecoration(
            gradient: EliteGradients.primary,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}

class EliteBadge extends StatelessWidget {
  const EliteBadge({
    required this.label,
    this.color = EliteColors.stravaOrange,
    this.icon,
    this.size = BadgeSize.medium,
    super.key,
  });

  final String label;
  final Color color;
  final IconData? icon;
  final BadgeSize size;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color.withAlpha(40), color.withAlpha(20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withAlpha(80), width: 1),
        boxShadow: EliteShadows.glow(color)
            .map((s) => s.copyWith(blurRadius: s.blurRadius / 2))
            .toList(),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: color), const SizedBox(width: 6)],
          Text(label,
              style: TextStyle(
                  color: color, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.3)),
        ],
      ),
    );
  }
}

enum BadgeSize { small, medium, large }