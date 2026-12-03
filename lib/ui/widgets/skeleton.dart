import 'package:material_ui/material_ui.dart';

import '../../i18n/i18n.dart';
import '../theme.dart';
import 'common.dart';
import 'controls.dart';

// Skeleton placeholders shown while the first prices load: grey blocks shaped like the page
// that is coming, with a soft light sweeping across them. One animation drives every block.

/// Runs the shimmer for the [SkeletonBox]es below it. Still when "reduce motion" is on.
class Shimmer extends StatefulWidget {
  const Shimmer({super.key, required this.child});

  final Widget child;

  @override
  State<Shimmer> createState() => _ShimmerState();
}

class _ShimmerState extends State<Shimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.of(context).disableAnimations) {
      _controller
        ..stop()
        ..value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _ShimmerScope(animation: _controller, child: widget.child);
}

class _ShimmerScope extends InheritedWidget {
  const _ShimmerScope({required this.animation, required super.child});

  final Animation<double> animation;

  @override
  bool updateShouldNotify(_ShimmerScope old) => old.animation != animation;
}

/// Moves the gradient across the box: from one width left of it to one width right.
class _SlideGradient extends GradientTransform {
  const _SlideGradient(this.t);

  final double t;

  @override
  Matrix4 transform(Rect bounds, {TextDirection? textDirection}) => Matrix4.translationValues(bounds.width * (t * 3 - 1.5), 0, 0);
}

/// One placeholder block. Shimmers when inside a [Shimmer].
class SkeletonBox extends StatelessWidget {
  const SkeletonBox({super.key, this.width, required this.height, this.radius = 4, this.circle = false});

  final double? width;
  final double height;
  final double radius;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    final c = context.c;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final base = dark ? c.lineStrong : c.line;
    final shine = dark ? Color.lerp(c.lineStrong, c.muted, 0.35)! : c.page;
    final animation = context.dependOnInheritedWidgetOfExactType<_ShimmerScope>()?.animation;
    Widget box(double t) => Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
            shape: circle ? BoxShape.circle : BoxShape.rectangle,
            borderRadius: circle ? null : BorderRadius.circular(radius),
            gradient: LinearGradient(
              colors: [base, shine, base],
              stops: const [0.3, 0.5, 0.7],
              transform: _SlideGradient(t),
            ),
          ),
        );
    if (animation == null) return box(0.5);
    return AnimatedBuilder(animation: animation, builder: (context, _) => box(animation.value));
  }
}

/// A few lines of placeholder text, the last one shorter.
class _Lines extends StatelessWidget {
  const _Lines({this.count = 2, this.height = 11});

  final int count;
  final double height;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (var i = 0; i < count; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          SkeletonBox(width: i == count - 1 && count > 1 ? box.maxWidth * 0.6 : box.maxWidth, height: height),
        ],
      ]);
    });
  }
}

/// Page heading: a title and a subtitle line.
class _Title extends StatelessWidget {
  const _Title();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SkeletonBox(width: 170, height: 24),
        SizedBox(height: 8),
        SkeletonBox(width: 250, height: 12),
      ]),
    );
  }
}

/// A row of filter chips.
class _Chips extends StatelessWidget {
  const _Chips({this.widths = const [84, 96, 72]});

  final List<double> widths;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(spacing: 8, runSpacing: 8, children: [for (final w in widths) SkeletonBox(width: w, height: 32, radius: 16)]),
    );
  }
}

/// A stat tile: small label, big figure, footnote.
class _Tile extends StatelessWidget {
  const _Tile();

  @override
  Widget build(BuildContext context) {
    return const AppCard(
      padding: EdgeInsets.all(14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [SkeletonBox(width: 26, height: 26, circle: true), SizedBox(width: 8), Expanded(child: SkeletonBox(height: 10))]),
        SizedBox(height: 12),
        SkeletonBox(width: 96, height: 22),
        SizedBox(height: 8),
        SkeletonBox(width: 70, height: 10),
      ]),
    );
  }
}

/// One auction row: avatar, name and date, price on the right.
class _Row extends StatelessWidget {
  const _Row();

  @override
  Widget build(BuildContext context) {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 8),
      child: Row(children: [
        SkeletonBox(width: 36, height: 36, circle: true),
        SizedBox(width: 12),
        Expanded(child: _Lines(height: 10)),
        SizedBox(width: 16),
        SkeletonBox(width: 64, height: 16),
      ]),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({this.rows = 3, this.heading = true});

  final int rows;
  final bool heading;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (heading) ...[const SkeletonBox(width: 140, height: 14), const SizedBox(height: 8)],
        for (var i = 0; i < rows; i++) const _Row(),
      ]),
    );
  }
}

/// A chart card: heading, then bars or a plotted area.
class _ChartCard extends StatelessWidget {
  const _ChartCard({this.height = 200, this.bars = false});

  final double height;
  final bool bars;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SkeletonBox(width: 150, height: 14),
        const SizedBox(height: 14),
        if (bars)
          LayoutBuilder(builder: (context, box) {
            return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final f in const [0.92, 0.8, 0.7, 0.58, 0.45, 0.33]) ...[
                Row(children: [
                  const SkeletonBox(width: 70, height: 10),
                  const SizedBox(width: 10),
                  SkeletonBox(width: (box.maxWidth - 80) * f, height: 18),
                ]),
                const SizedBox(height: 10),
              ],
            ]);
          })
        else
          SkeletonBox(height: height, radius: 6),
      ]),
    );
  }
}

const _gap = SizedBox(height: 12);

/// Placeholder for the page on [tab] (0 Today, 1 Auctions, 2 Compare, 3 History, 4 Sources).
/// On Today, [simple] picks the farmer view's shape.
class PageSkeleton extends StatelessWidget {
  const PageSkeleton({super.key, required this.tab, this.simple = true});

  final int tab;
  final bool simple;

  @override
  Widget build(BuildContext context) {
    final children = switch (tab) {
      1 => const [_Title(), _Chips(widths: [110, 140]), _ListCard(rows: 6, heading: false)],
      2 => const [_Title(), _Chips(), _ChartCard(bars: true)],
      3 => const [_Title(), _Chips(widths: [60, 60, 60, 60]), _ChartCard(height: 220), _gap, TileGrid(children: [_Tile(), _Tile()])],
      4 => const [
          _Title(),
          AppCard(child: _Lines(count: 4)),
          _gap,
          TileGrid(children: [_Tile(), _Tile(), _Tile()]),
          _gap,
          AppCard(child: _Lines(count: 5)),
        ],
      _ when simple => const [_SimpleToday()],
      _ => const [
          _Title(),
          TileGrid(children: [_Tile(), _Tile(), _Tile(), _Tile()]),
          _gap,
          _ChartCard(),
          _gap,
          _ListCard(),
        ],
    };
    return Semantics(
      label: t('splash.loading'),
      liveRegion: true,
      child: ExcludeSemantics(
        child: Shimmer(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)),
      ),
    );
  }
}

/// The farmer view: one big price, highest and lowest, then each auction.
class _SimpleToday extends StatelessWidget {
  const _SimpleToday();

  @override
  Widget build(BuildContext context) {
    return const Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AppCard(
        padding: EdgeInsets.all(20),
        child: Column(children: [
          SkeletonBox(width: 190, height: 13),
          SizedBox(height: 16),
          SkeletonBox(width: 210, height: 46, radius: 6),
          SizedBox(height: 12),
          SkeletonBox(width: 150, height: 12),
          SizedBox(height: 18),
          Row(children: [
            Expanded(child: SkeletonBox(height: 56, radius: 6)),
            SizedBox(width: 10),
            Expanded(child: SkeletonBox(height: 56, radius: 6)),
          ]),
        ]),
      ),
      _gap,
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SkeletonBox(width: 120, height: 14),
          SizedBox(height: 12),
          SkeletonBox(height: 44, radius: 6),
          SizedBox(height: 10),
          SkeletonBox(width: 160, height: 12),
        ]),
      ),
      _gap,
      _ListCard(),
    ]);
  }
}
