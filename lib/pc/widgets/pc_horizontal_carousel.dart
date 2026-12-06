import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/theme.dart';

/// Desktop-friendly horizontal shelf with left/right hover scroll arrows
/// and mouse-drag scrolling support.
class PcHorizontalCarousel extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final double height;
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double itemSpacing;
  final EdgeInsetsGeometry padding;

  const PcHorizontalCarousel({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.height,
    required this.itemCount,
    required this.itemBuilder,
    this.itemSpacing = 18,
    this.padding = const EdgeInsets.symmetric(horizontal: 32),
  });

  @override
  State<PcHorizontalCarousel> createState() => _PcHorizontalCarouselState();
}

class _PcHorizontalCarouselState extends State<PcHorizontalCarousel> {
  final ScrollController _scrollController = ScrollController();
  bool _hovered = false;
  bool _canScrollLeft = false;
  bool _canScrollRight = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_updateArrows);
    WidgetsBinding.instance.addPostFrameCallback((_) => _updateArrows());
  }

  @override
  void dispose() {
    _scrollController.removeListener(_updateArrows);
    _scrollController.dispose();
    super.dispose();
  }

  void _updateArrows() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final left = pos.pixels > 8;
    final right = pos.pixels < pos.maxScrollExtent - 8;
    if (left != _canScrollLeft || right != _canScrollRight) {
      setState(() {
        _canScrollLeft = left;
        _canScrollRight = right;
      });
    }
  }

  void _scrollBy(double delta) {
    if (!_scrollController.hasClients) return;
    final target = (_scrollController.offset + delta).clamp(
      0.0,
      _scrollController.position.maxScrollExtent,
    );
    _scrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 360),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.itemCount == 0) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header
        Padding(
          padding: widget.padding,
          child: Row(
            children: [
              Text(
                widget.title,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
              ),
              if (widget.subtitle != null) ...[
                const SizedBox(width: 12),
                Text(
                  widget.subtitle!,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.textSecondary,
                      ),
                ),
              ],
              const Spacer(),
              if (widget.trailing != null) widget.trailing!,
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Carousel row with edge hover arrows
        MouseRegion(
          onEnter: (_) {
            setState(() => _hovered = true);
            _updateArrows();
          },
          onExit: (_) => setState(() => _hovered = false),
          child: SizedBox(
            height: widget.height,
            child: Stack(
              children: [
                ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context).copyWith(
                    dragDevices: {
                      PointerDeviceKind.mouse,
                      PointerDeviceKind.touch,
                      PointerDeviceKind.trackpad,
                    },
                  ),
                  child: ListView.separated(
                    controller: _scrollController,
                    scrollDirection: Axis.horizontal,
                    padding: widget.padding,
                    itemCount: widget.itemCount,
                    separatorBuilder: (_, _) =>
                        SizedBox(width: widget.itemSpacing),
                    itemBuilder: widget.itemBuilder,
                  ),
                ),

                // Left scroll button
                if (_canScrollLeft)
                  Positioned(
                    left: 8,
                    top: 0,
                    bottom: 40,
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: _hovered ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 160),
                        child: _ScrollArrowButton(
                          icon: Icons.chevron_left_rounded,
                          onTap: () => _scrollBy(-620),
                        ),
                      ),
                    ),
                  ),

                // Right scroll button
                if (_canScrollRight)
                  Positioned(
                    right: 8,
                    top: 0,
                    bottom: 40,
                    child: Center(
                      child: AnimatedOpacity(
                        opacity: _hovered ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 160),
                        child: _ScrollArrowButton(
                          icon: Icons.chevron_right_rounded,
                          onTap: () => _scrollBy(620),
                        ),
                      ),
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

class _ScrollArrowButton extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _ScrollArrowButton({required this.icon, required this.onTap});

  @override
  State<_ScrollArrowButton> createState() => _ScrollArrowButtonState();
}

class _ScrollArrowButtonState extends State<_ScrollArrowButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: _hovered
                ? AppTheme.primaryAccent
                : AppTheme.backgroundSecondary.withValues(alpha: 0.92),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: _hovered ? 0.3 : 0.14),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.5),
                blurRadius: 12,
              ),
            ],
          ),
          child: Icon(widget.icon, color: Colors.white, size: 28),
        ),
      ),
    );
  }
}
