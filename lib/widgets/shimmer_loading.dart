import 'package:flutter/material.dart';
import '../core/theme.dart';

/// App-wide animated shimmer effect tailored to Streamly's dark palette.
class ShimmerEffect extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const ShimmerEffect({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1400),
  });

  @override
  State<ShimmerEffect> createState() => _ShimmerEffectState();
}

class _ShimmerEffectState extends State<ShimmerEffect>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = _controller.value * 2 - 1; // -1.0 to 1.0
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(-1.0 + slide * 1.5, -0.3),
              end: Alignment(1.0 + slide * 1.5, 0.3),
              colors: const [
                Color(0xFF1A1A23),
                Color(0xFF282838),
                Color(0xFF332D48),
                Color(0xFF282838),
                Color(0xFF1A1A23),
              ],
              stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

/// Basic rounded skeleton block used inside [ShimmerEffect].
class ShimmerBox extends StatelessWidget {
  final double? width;
  final double? height;
  final double borderRadius;

  const ShimmerBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = 12,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: AppTheme.backgroundSecondary,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Full-bleed shimmer placeholder for loading network images.
class ImageShimmer extends StatelessWidget {
  final double borderRadius;

  const ImageShimmer({super.key, this.borderRadius = 0});

  @override
  Widget build(BuildContext context) {
    return ShimmerEffect(
      child: ShimmerBox(
        width: double.infinity,
        height: double.infinity,
        borderRadius: borderRadius,
      ),
    );
  }
}

/// Mobile home screen skeleton: hero banner + horizontal poster carousels.
class HomeShimmer extends StatelessWidget {
  const HomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerEffect(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          // Hero carousel skeleton
          const ShimmerBox(
            width: double.infinity,
            height: 460,
            borderRadius: 0,
          ),
          const SizedBox(height: 24),
          // Carousel sections
          for (int section = 0; section < 2; section++) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  ShimmerBox(width: 150, height: 20, borderRadius: 6),
                  ShimmerBox(width: 56, height: 14, borderRadius: 6),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              height: 195,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: 5,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, _) => const ShimmerBox(
                  width: 130,
                  height: 195,
                  borderRadius: 12,
                ),
              ),
            ),
            const SizedBox(height: 28),
          ],
        ],
      ),
    );
  }
}

/// Desktop home screen skeleton: widescreen hero + horizontal card rows.
class PcHomeShimmer extends StatelessWidget {
  const PcHomeShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerEffect(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(36, 24, 36, 40),
        children: [
          // Widescreen hero banner skeleton
          const ShimmerBox(
            width: double.infinity,
            height: 420,
            borderRadius: 24,
          ),
          const SizedBox(height: 36),
          for (int row = 0; row < 2; row++) ...[
            const ShimmerBox(width: 210, height: 24, borderRadius: 8),
            const SizedBox(height: 16),
            SizedBox(
              height: 290,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 7,
                separatorBuilder: (_, _) => const SizedBox(width: 18),
                itemBuilder: (_, _) => const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ShimmerBox(width: 175, height: 245, borderRadius: 14),
                    SizedBox(height: 10),
                    ShimmerBox(width: 130, height: 14, borderRadius: 6),
                    SizedBox(height: 6),
                    ShimmerBox(width: 85, height: 11, borderRadius: 5),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 32),
          ],
        ],
      ),
    );
  }
}

/// Grid skeleton for Discover, Search, Genre Movies, and My List screens.
class PosterGridShimmer extends StatelessWidget {
  final int? crossAxisCount;
  final double? maxCrossAxisExtent;
  final double childAspectRatio;
  final double crossAxisSpacing;
  final double mainAxisSpacing;
  final EdgeInsetsGeometry padding;
  final int itemCount;
  final bool showLabels;

  const PosterGridShimmer({
    super.key,
    this.crossAxisCount,
    this.maxCrossAxisExtent,
    this.childAspectRatio = 0.65,
    this.crossAxisSpacing = 12,
    this.mainAxisSpacing = 12,
    this.padding = const EdgeInsets.all(16),
    this.itemCount = 12,
    this.showLabels = false,
  });

  @override
  Widget build(BuildContext context) {
    final SliverGridDelegate delegate = maxCrossAxisExtent != null
        ? SliverGridDelegateWithMaxCrossAxisExtent(
            maxCrossAxisExtent: maxCrossAxisExtent!,
            childAspectRatio: childAspectRatio,
            crossAxisSpacing: crossAxisSpacing,
            mainAxisSpacing: mainAxisSpacing,
          )
        : SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount ?? 3,
            childAspectRatio: childAspectRatio,
            crossAxisSpacing: crossAxisSpacing,
            mainAxisSpacing: mainAxisSpacing,
          );

    return ShimmerEffect(
      child: GridView.builder(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        gridDelegate: delegate,
        itemCount: itemCount,
        itemBuilder: (_, _) {
          if (!showLabels) {
            return const ShimmerBox(borderRadius: 12);
          }
          return const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: ShimmerBox(borderRadius: 14)),
              SizedBox(height: 10),
              ShimmerBox(width: 110, height: 13, borderRadius: 5),
              SizedBox(height: 5),
              ShimmerBox(width: 72, height: 10, borderRadius: 5),
            ],
          );
        },
      ),
    );
  }
}

/// Inline shimmer for metadata / overview / cast sections on details screens.
class DetailsSectionShimmer extends StatelessWidget {
  final bool compact;

  const DetailsSectionShimmer({super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    return ShimmerEffect(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 8 : 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const ShimmerBox(width: 140, height: 16, borderRadius: 6),
            const SizedBox(height: 12),
            const ShimmerBox(
              width: double.infinity,
              height: 14,
              borderRadius: 6,
            ),
            const SizedBox(height: 8),
            const ShimmerBox(width: 240, height: 14, borderRadius: 6),
            if (!compact) ...[
              const SizedBox(height: 20),
              SizedBox(
                height: 120,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: 5,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, _) => const Column(
                    children: [
                      ShimmerBox(width: 72, height: 72, borderRadius: 36),
                      SizedBox(height: 8),
                      ShimmerBox(width: 64, height: 11, borderRadius: 5),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Shimmer list for loading TV show episodes.
class EpisodesShimmer extends StatelessWidget {
  final int itemCount;

  const EpisodesShimmer({super.key, this.itemCount = 4});

  @override
  Widget build(BuildContext context) {
    return ShimmerEffect(
      child: Column(
        children: [
          for (int i = 0; i < itemCount; i++) ...[
            const Row(
              children: [
                ShimmerBox(width: 132, height: 76, borderRadius: 10),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ShimmerBox(width: 170, height: 15, borderRadius: 6),
                      SizedBox(height: 8),
                      ShimmerBox(
                        width: double.infinity,
                        height: 11,
                        borderRadius: 5,
                      ),
                      SizedBox(height: 6),
                      ShimmerBox(width: 110, height: 11, borderRadius: 5),
                    ],
                  ),
                ),
              ],
            ),
            if (i < itemCount - 1) const SizedBox(height: 14),
          ],
        ],
      ),
    );
  }
}

/// Shimmer layout for App Settings while loading local preferences.
class SettingsShimmer extends StatelessWidget {
  const SettingsShimmer({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerEffect(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: const Column(
              children: [
                ShimmerBox(
                  width: double.infinity,
                  height: 86,
                  borderRadius: 16,
                ),
                SizedBox(height: 24),
                ShimmerBox(
                  width: double.infinity,
                  height: 210,
                  borderRadius: 18,
                ),
                SizedBox(height: 20),
                ShimmerBox(
                  width: double.infinity,
                  height: 150,
                  borderRadius: 18,
                ),
                SizedBox(height: 20),
                ShimmerBox(
                  width: double.infinity,
                  height: 180,
                  borderRadius: 18,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Sleek shimmer overlay while the video stream initializes.
class PlayerShimmer extends StatelessWidget {
  final String label;

  const PlayerShimmer({super.key, this.label = 'Loading stream...'});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ShimmerEffect(
          child: ShimmerBox(
            width: double.infinity,
            height: double.infinity,
            borderRadius: 0,
          ),
        ),
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.12),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.play_circle_outline_rounded,
                  color: AppTheme.primaryAccent,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  label,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
