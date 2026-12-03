import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme.dart';

// Floating "liquid glass" tab bar: a frosted, translucent capsule that blurs the page
// scrolling behind it, with a glossy lens that slides to the selected tab.

class GlassNavItem {
  const GlassNavItem({required this.icon, required this.selectedIcon, required this.label});

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}

class GlassNavBar extends StatelessWidget {
  const GlassNavBar({super.key, required this.items, required this.selectedIndex, required this.onSelected});

  final List<GlassNavItem> items;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Height of the bar itself (without the floating margin).
  static const double barHeight = 68;

  /// Space pages should leave at the bottom so content can scroll clear of the bar.
  static double reservedHeight(BuildContext context) => barHeight + 24 + MediaQuery.paddingOf(context).bottom;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final radius = BorderRadius.circular(30);
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: DecoratedBox(
            // Soft floating shadow under the glass.
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: [
                BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.45 : 0.12), blurRadius: 30, offset: const Offset(0, 12)),
                BoxShadow(color: Colors.black.withValues(alpha: dark ? 0.25 : 0.05), blurRadius: 6, offset: const Offset(0, 2)),
              ],
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: Container(
                  height: barHeight,
                  decoration: BoxDecoration(
                    borderRadius: radius,
                    // Frosted tint, a little lighter at the top like light catching glass.
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: dark
                          ? [Colors.white.withValues(alpha: 0.14), Colors.white.withValues(alpha: 0.06)]
                          : [Colors.white.withValues(alpha: 0.78), Colors.white.withValues(alpha: 0.55)],
                    ),
                    border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.16 : 0.7), width: 1),
                  ),
                  child: LayoutBuilder(builder: (context, box) {
                    final itemWidth = box.maxWidth / items.length;
                    return Stack(children: [
                      // Thin specular highlight along the top edge.
                      Positioned(
                        left: 24,
                        right: 24,
                        top: 0,
                        child: Container(
                          height: 1.2,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(colors: [
                              Colors.white.withValues(alpha: 0),
                              Colors.white.withValues(alpha: dark ? 0.35 : 0.95),
                              Colors.white.withValues(alpha: 0),
                            ]),
                          ),
                        ),
                      ),
                      // The sliding glass lens behind the selected tab.
                      AnimatedPositioned(
                        duration: reduceMotion ? Duration.zero : const Duration(milliseconds: 420),
                        curve: Curves.easeOutBack,
                        left: itemWidth * selectedIndex + 6,
                        top: 6,
                        width: itemWidth - 12,
                        height: barHeight - 12,
                        child: _Lens(color: c.accent, dark: dark),
                      ),
                      Row(children: [
                        for (var i = 0; i < items.length; i++)
                          Expanded(
                            child: _NavButton(
                              item: items[i],
                              selected: i == selectedIndex,
                              reduceMotion: reduceMotion,
                              onTap: () {
                                if (i != selectedIndex) HapticFeedback.selectionClick();
                                onSelected(i);
                              },
                            ),
                          ),
                      ]),
                    ]);
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Glossy capsule: tinted with the accent colour, brighter at the top, with a fine rim.
class _Lens extends StatelessWidget {
  const _Lens({required this.color, required this.dark});

  final Color color;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.alphaBlend(Colors.white.withValues(alpha: dark ? 0.18 : 0.75), color.withValues(alpha: dark ? 0.35 : 0.18)),
            color.withValues(alpha: dark ? 0.22 : 0.12),
          ],
        ),
        border: Border.all(color: Colors.white.withValues(alpha: dark ? 0.22 : 0.9), width: 1),
        boxShadow: [BoxShadow(color: color.withValues(alpha: dark ? 0.35 : 0.18), blurRadius: 14, offset: const Offset(0, 4))],
      ),
    );
  }
}

class _NavButton extends StatelessWidget {
  const _NavButton({required this.item, required this.selected, required this.reduceMotion, required this.onTap});

  final GlassNavItem item;
  final bool selected;
  final bool reduceMotion;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final color = selected ? c.accent : c.body.withValues(alpha: 0.85);
    final duration = reduceMotion ? Duration.zero : const Duration(milliseconds: 260);
    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 34,
        highlightShape: BoxShape.circle,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedScale(
              scale: selected ? 1.14 : 1,
              duration: duration,
              curve: Curves.easeOutBack,
              child: AnimatedSwitcher(
                duration: duration,
                transitionBuilder: (child, a) => FadeTransition(opacity: a, child: child),
                child: Icon(selected ? item.selectedIcon : item.icon, key: ValueKey(selected), size: 24, color: color),
              ),
            ),
            const SizedBox(height: 3),
            AnimatedDefaultTextStyle(
              duration: duration,
              style: TextStyle(fontSize: 11, letterSpacing: 0.2, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: color),
              child: Text(item.label, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
      ),
    );
  }
}
