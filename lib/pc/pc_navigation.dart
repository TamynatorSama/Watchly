import 'dart:math' as math;
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../core/theme.dart';
import '../models/local_profile.dart';
import '../services/app_settings_service.dart';
import '../services/profile_service.dart';
import '../services/supabase_service.dart';
import '../widgets/profile_avatar.dart';
import 'screens/pc_discover_screen.dart';
import 'screens/pc_home_screen.dart';
import 'screens/pc_my_list_screen.dart';
import 'screens/pc_profile_screen.dart';
import 'screens/pc_search_screen.dart';

/// PC-first application shell with a smooth, animated Plex/Spotify-style
/// left sidebar rail.
class PcNavigation extends StatefulWidget {
  const PcNavigation({super.key});

  @override
  State<PcNavigation> createState() => _PcNavigationState();
}

class _PcNavigationState extends State<PcNavigation>
    with TickerProviderStateMixin {
  static const double _collapsedWidth = 76.0;
  static const double _expandedWidth = 232.0;

  int _currentIndex = 0;
  bool _sidebarCollapsed = false;
  bool _lastEffectiveCollapsed = false;

  // Notifies tabs when they become active so My List / Home / Profile stay synced.
  final ValueNotifier<int> _activeTabNotifier = ValueNotifier<int>(0);

  // Drives smooth grow/shrink width, horizontal label reveal, and vertical section collapse.
  late final AnimationController _sidebarController;
  late final Animation<double> _sidebarCurve;

  // Fires a 360° icon rotation after the grow/shrink transition finishes in either direction.
  late final AnimationController _iconSpinController;
  late final Animation<double> _iconSpinCurve;

  // Rotates the collapse/expand arrow 180° after the transition completes.
  late final AnimationController _toggleArrowController;
  late final Animation<double> _toggleArrowCurve;

  bool _hasInteracted = false;
  double _spinDirection = 1.0;

  @override
  void initState() {
    super.initState();
    ProfileService().loadProfile();

    _sidebarController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      value: 1.0, // Starts expanded
    );
    _sidebarCurve = CurvedAnimation(
      parent: _sidebarController,
      curve: Curves.easeInOutCubicEmphasized,
      reverseCurve: Curves.easeInOutCubicEmphasized,
    );

    _iconSpinController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _iconSpinCurve = CurvedAnimation(
      parent: _iconSpinController,
      curve: Curves.easeOutBack,
    );

    _toggleArrowController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 280),
      value:
          0.0, // 0.0 = pointing left (collapse), 1.0 = pointing right (expand)
    );
    _toggleArrowCurve = CurvedAnimation(
      parent: _toggleArrowController,
      curve: Curves.easeInOutCubic,
    );

    _sidebarController.addStatusListener((status) {
      if (!_hasInteracted) return;
      if (status == AnimationStatus.completed) {
        // Finished expanding -> rotate icons clockwise & flip arrow back to left
        _spinDirection = 1.0;
        _iconSpinController.forward(from: 0.0);
        _toggleArrowController.reverse();
      } else if (status == AnimationStatus.dismissed) {
        // Finished collapsing -> rotate icons counter-clockwise & flip arrow to right
        _spinDirection = -1.0;
        _iconSpinController.forward(from: 0.0);
        _toggleArrowController.forward();
      }
    });
  }

  @override
  void dispose() {
    _activeTabNotifier.dispose();
    _sidebarController.dispose();
    _iconSpinController.dispose();
    _toggleArrowController.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    if (_currentIndex == index) return;
    setState(() => _currentIndex = index);
    _activeTabNotifier.value = index;
  }

  void _toggleSidebar() {
    _hasInteracted = true;
    setState(() => _sidebarCollapsed = !_sidebarCollapsed);
  }

  void _syncSidebarAnimation(bool effectiveCollapsed) {
    if (effectiveCollapsed == _lastEffectiveCollapsed) return;
    _lastEffectiveCollapsed = effectiveCollapsed;
    if (effectiveCollapsed) {
      _sidebarController.reverse();
    } else {
      _sidebarController.forward();
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final canExpand = screenWidth >= 1050;
    final effectiveCollapsed = _sidebarCollapsed || !canExpand;
    _syncSidebarAnimation(effectiveCollapsed);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyK, control: true): () =>
            _selectTab(2),
        const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () =>
            _selectTab(2),
        const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
            _selectTab(0),
        const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
            _selectTab(1),
        const SingleActivator(LogicalKeyboardKey.digit3, alt: true): () =>
            _selectTab(2),
        const SingleActivator(LogicalKeyboardKey.digit4, alt: true): () =>
            _selectTab(3),
        const SingleActivator(LogicalKeyboardKey.digit5, alt: true): () =>
            _selectTab(4),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: AppTheme.backgroundMain,
          body: Row(
            children: [
              // ===== SMOOTH GROW/SHRINK LEFT SIDEBAR RAIL =====
              AnimatedBuilder(
                animation: Listenable.merge([
                  _sidebarCurve,
                  _iconSpinCurve,
                  _toggleArrowCurve,
                ]),
                builder: (context, _) {
                  final t = _sidebarCurve.value;
                  final width = lerpDouble(_collapsedWidth, _expandedWidth, t)!;
                  final labelOpacity = ((t - 0.25) / 0.75).clamp(0.0, 1.0);
                  final isCollapsed = t < 0.5;
                  // Full 360° spin angle when transition completes in either direction
                  final iconSpinAngle =
                      _iconSpinCurve.value * 2 * math.pi * _spinDirection;
                  // 180° flip for the collapse/expand chevron after transition completes
                  final arrowFlipAngle = _toggleArrowCurve.value * math.pi;

                  return Container(
                    width: width,
                    clipBehavior: Clip.hardEdge,
                    decoration: BoxDecoration(
                      color: const Color(0xFF12121A),
                      border: Border(
                        right: BorderSide(
                          color: Colors.white.withValues(alpha: 0.07),
                          width: 1,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Brand Header (logo stays centered at 20px left in both 76px & 232px)
                        SizedBox(
                          height: 76,
                          child: ClipRect(
                            child: OverflowBox(
                              minWidth: _expandedWidth,
                              maxWidth: _expandedWidth,
                              alignment: Alignment.centerLeft,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  20,
                                  22,
                                  16,
                                  18,
                                ),
                                child: Row(
                                  children: [
                                    Transform.rotate(
                                      angle: iconSpinAngle,
                                      child: Container(
                                        width: 36,
                                        height: 36,
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [
                                              AppTheme.primaryAccent,
                                              Color(0xFF6B3CD6),
                                            ],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            10,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppTheme.primaryAccent
                                                  .withValues(alpha: 0.35),
                                              blurRadius: 12,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 24,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Opacity(
                                        opacity: labelOpacity,
                                        child: Text(
                                          'Watchly',
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                letterSpacing: 0.3,
                                              ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),

                        // Collapse / Expand Toggle Row (always in the same position)
                        if (canExpand)
                          _SidebarToggleButton(
                            isCollapsed: isCollapsed,
                            labelOpacity: labelOpacity,
                            arrowAngle: arrowFlipAngle,
                            onTap: _toggleSidebar,
                          ),

                        // Smoothly collapsing Quick Search Trigger (bounded height prevents OverflowBox crash)
                        ClipRect(
                          child: Align(
                            alignment: Alignment.topLeft,
                            heightFactor: t.clamp(0.0, 1.0),
                            child: SizedBox(
                              height: 58,
                              child: Opacity(
                                opacity: labelOpacity,
                                child: OverflowBox(
                                  minWidth: _expandedWidth,
                                  maxWidth: _expandedWidth,
                                  minHeight: 58,
                                  maxHeight: 58,
                                  alignment: Alignment.centerLeft,
                                  child: Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      16,
                                      8,
                                      16,
                                      12,
                                    ),
                                    child: _SidebarSearchTrigger(
                                      isActive: _currentIndex == 2,
                                      onTap: () => _selectTab(2),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                        // BROWSE header (smooth vertical collapse)
                        _SidebarSectionHeader(
                          title: 'BROWSE',
                          expandFactor: t,
                          opacity: labelOpacity,
                        ),

                        _SidebarNavItem(
                          icon: Icons.home_outlined,
                          activeIcon: Icons.home_rounded,
                          label: 'Home',
                          selected: _currentIndex == 0,
                          collapsed: isCollapsed,
                          labelOpacity: labelOpacity,
                          iconRotation: iconSpinAngle,
                          onTap: () => _selectTab(0),
                        ),
                        _SidebarNavItem(
                          icon: Icons.explore_outlined,
                          activeIcon: Icons.explore_rounded,
                          label: 'Discover',
                          selected: _currentIndex == 1,
                          collapsed: isCollapsed,
                          labelOpacity: labelOpacity,
                          iconRotation: iconSpinAngle,
                          onTap: () => _selectTab(1),
                        ),
                        _SidebarNavItem(
                          icon: Icons.search_rounded,
                          activeIcon: Icons.search_rounded,
                          label: 'Search',
                          selected: _currentIndex == 2,
                          collapsed: isCollapsed,
                          labelOpacity: labelOpacity,
                          iconRotation: iconSpinAngle,
                          onTap: () => _selectTab(2),
                        ),

                        const SizedBox(height: 14),

                        // LIBRARY header (smooth vertical collapse)
                        _SidebarSectionHeader(
                          title: 'LIBRARY',
                          expandFactor: t,
                          opacity: labelOpacity,
                        ),

                        _SidebarNavItem(
                          icon: Icons.bookmark_outline_rounded,
                          activeIcon: Icons.bookmark_rounded,
                          label: 'My List',
                          selected: _currentIndex == 3,
                          collapsed: isCollapsed,
                          labelOpacity: labelOpacity,
                          iconRotation: iconSpinAngle,
                          onTap: () => _selectTab(3),
                        ),

                        const Spacer(),

                        Divider(
                          color: Colors.white.withValues(alpha: 0.07),
                          height: 1,
                        ),

                        // Profile footer tile
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: _SidebarProfileTile(
                            selected: _currentIndex == 4,
                            collapsed: isCollapsed,
                            labelOpacity: labelOpacity,
                            iconRotation: iconSpinAngle,
                            onTap: () => _selectTab(4),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),

              // ===== MAIN CONTENT AREA =====
              Expanded(
                child: IndexedStack(
                  index: _currentIndex,
                  children: [
                    PcHomeScreen(
                      activeTabNotifier: _activeTabNotifier,
                      tabIndex: 0,
                      onNavigateToTab: _selectTab,
                    ),
                    const PcDiscoverScreen(),
                    const PcSearchScreen(),
                    PcMyListScreen(
                      activeTabNotifier: _activeTabNotifier,
                      tabIndex: 3,
                      embeddedInSidebar: true,
                    ),
                    PcProfileScreen(
                      activeTabNotifier: _activeTabNotifier,
                      tabIndex: 4,
                      onOpenMyList: () => _selectTab(3),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarSectionHeader extends StatelessWidget {
  final String title;
  final double expandFactor;
  final double opacity;

  const _SidebarSectionHeader({
    required this.title,
    required this.expandFactor,
    required this.opacity,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: Align(
        alignment: Alignment.topLeft,
        heightFactor: expandFactor.clamp(0.0, 1.0),
        child: Opacity(
          opacity: opacity,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 6, 16, 8),
            child: Text(
              title,
              style: TextStyle(
                color: AppTheme.textSecondary.withValues(alpha: 0.6),
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
              ),
              maxLines: 1,
              overflow: TextOverflow.clip,
            ),
          ),
        ),
      ),
    );
  }
}

class _SidebarToggleButton extends StatefulWidget {
  final bool isCollapsed;
  final double labelOpacity;
  final double arrowAngle;
  final VoidCallback onTap;

  const _SidebarToggleButton({
    required this.isCollapsed,
    required this.labelOpacity,
    required this.arrowAngle,
    required this.onTap,
  });

  @override
  State<_SidebarToggleButton> createState() => _SidebarToggleButtonState();
}

class _SidebarToggleButtonState extends State<_SidebarToggleButton> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final button = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
          height: 40,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: _hovered
                ? Colors.white.withValues(alpha: 0.07)
                : Colors.white.withValues(alpha: 0.03),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: Colors.white.withValues(alpha: _hovered ? 0.14 : 0.06),
            ),
          ),
          child: OverflowBox(
            minWidth: 208,
            maxWidth: 208,
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14.5),
              child: Row(
                children: [
                  Transform.rotate(
                    angle: widget.arrowAngle,
                    child: Icon(
                      Icons.keyboard_double_arrow_left_rounded,
                      color: _hovered ? Colors.white : AppTheme.textSecondary,
                      size: 21,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Opacity(
                      opacity: widget.labelOpacity,
                      child: Text(
                        'Collapse Sidebar',
                        style: TextStyle(
                          color: _hovered
                              ? Colors.white
                              : AppTheme.textSecondary,
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.isCollapsed) {
      return Tooltip(message: 'Expand sidebar', child: button);
    }
    return button;
  }
}

class _SidebarSearchTrigger extends StatefulWidget {
  final bool isActive;
  final VoidCallback onTap;

  const _SidebarSearchTrigger({required this.isActive, required this.onTap});

  @override
  State<_SidebarSearchTrigger> createState() => _SidebarSearchTriggerState();
}

class _SidebarSearchTriggerState extends State<_SidebarSearchTrigger> {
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
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: _hovered || widget.isActive
                ? AppTheme.backgroundSecondary
                : Colors.white.withValues(alpha: 0.04),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: widget.isActive
                  ? AppTheme.primaryAccent.withValues(alpha: 0.6)
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search_rounded,
                size: 16,
                color: AppTheme.textSecondary,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Quick search...',
                  style: TextStyle(
                    color: AppTheme.textSecondary,
                    fontSize: 12.5,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              ValueListenableBuilder<AppSettings>(
                valueListenable: AppSettingsService.notifier,
                builder: (context, settings, _) {
                  if (!settings.showKeyboardHints) {
                    return const SizedBox.shrink();
                  }
                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.07),
                      borderRadius: BorderRadius.circular(5),
                    ),
                    child: const Text(
                      'Ctrl K',
                      style: TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SidebarNavItem extends StatefulWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final bool collapsed;
  final double labelOpacity;
  final double iconRotation;
  final VoidCallback onTap;

  const _SidebarNavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.collapsed,
    this.labelOpacity = 1.0,
    this.iconRotation = 0.0,
    required this.onTap,
  });

  @override
  State<_SidebarNavItem> createState() => _SidebarNavItemState();
}

class _SidebarNavItemState extends State<_SidebarNavItem> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(11);
    final child = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          height: 44,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: _hovered && !widget.selected
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.transparent,
            borderRadius: borderRadius,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Left-to-right fill (background + border) on select, right-to-left drain on deselect
              _LeftToRightSelectionFill(
                selected: widget.selected,
                borderRadius: borderRadius,
              ),

              // Foreground icon + label + active indicator
              OverflowBox(
                minWidth: 208,
                maxWidth: 208,
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14.5),
                  child: Row(
                    children: [
                      Transform.rotate(
                        angle: widget.iconRotation,
                        child: Icon(
                          widget.selected ? widget.activeIcon : widget.icon,
                          color: widget.selected
                              ? AppTheme.primaryAccent
                              : (_hovered
                                    ? Colors.white
                                    : AppTheme.textSecondary),
                          size: 21,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Opacity(
                          opacity: widget.labelOpacity,
                          child: Text(
                            widget.label,
                            style: TextStyle(
                              color: widget.selected
                                  ? Colors.white
                                  : (_hovered
                                        ? Colors.white
                                        : AppTheme.textSecondary),
                              fontWeight: widget.selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                              fontSize: 14,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (widget.selected)
                        Opacity(
                          opacity: widget.labelOpacity,
                          child: Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: AppTheme.primaryAccent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.collapsed) {
      return Tooltip(message: widget.label, child: child);
    }
    return child;
  }
}

class _SidebarProfileTile extends StatefulWidget {
  final bool selected;
  final bool collapsed;
  final double labelOpacity;
  final double iconRotation;
  final VoidCallback onTap;

  const _SidebarProfileTile({
    required this.selected,
    required this.collapsed,
    this.labelOpacity = 1.0,
    this.iconRotation = 0.0,
    required this.onTap,
  });

  @override
  State<_SidebarProfileTile> createState() => _SidebarProfileTileState();
}

class _SidebarProfileTileState extends State<_SidebarProfileTile> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(12);
    final tile = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: Container(
          height: 52,
          clipBehavior: Clip.hardEdge,
          decoration: BoxDecoration(
            color: _hovered && !widget.selected
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.transparent,
            borderRadius: borderRadius,
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Left-to-right fill (background + border) on select, right-to-left drain on deselect
              _LeftToRightSelectionFill(
                selected: widget.selected,
                borderRadius: borderRadius,
              ),

              // Foreground avatar + profile info
              OverflowBox(
                minWidth: 208,
                maxWidth: 208,
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: ValueListenableBuilder<LocalProfile>(
                    valueListenable: ProfileService.notifier,
                    builder: (context, profile, _) {
                      return ValueListenableBuilder<AuthSnapshot>(
                        valueListenable: SupabaseService.authNotifier,
                        builder: (context, auth, _) {
                          return Row(
                            children: [
                              Transform.rotate(
                                angle: widget.iconRotation,
                                child: ProfileAvatar(
                                  profile: profile,
                                  radius: 17,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Opacity(
                                  opacity: widget.labelOpacity,
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        profile.name,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      Text(
                                        auth.isSignedIn
                                            ? 'Cloud Sync Active'
                                            : 'Guest • Sign in to sync',
                                        style: TextStyle(
                                          color: auth.isSignedIn
                                              ? const Color(0xFF4DB6AC)
                                              : AppTheme.textSecondary,
                                          fontSize: 11,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (widget.collapsed) {
      return Tooltip(message: 'Profile & Settings', child: tile);
    }
    return tile;
  }
}

/// Animates the selected background color and rounded border filling from left
/// to right on selection, and draining back right-to-left on deselection.
class _LeftToRightSelectionFill extends StatelessWidget {
  final bool selected;
  final BorderRadius borderRadius;

  const _LeftToRightSelectionFill({
    required this.selected,
    required this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(end: selected ? 1.0 : 0.0),
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
      builder: (context, progress, child) {
        if (progress <= 0.001) return const SizedBox.shrink();
        return ClipRect(
          clipper: _LeftToRightRectClipper(progress),
          child: child,
        );
      },
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppTheme.primaryAccent.withValues(alpha: 0.18),
          borderRadius: borderRadius,
          border: Border.all(
            color: AppTheme.primaryAccent.withValues(alpha: 0.55),
            width: 1.2,
          ),
        ),
      ),
    );
  }
}

class _LeftToRightRectClipper extends CustomClipper<Rect> {
  final double progress;

  const _LeftToRightRectClipper(this.progress);

  @override
  Rect getClip(Size size) =>
      Rect.fromLTWH(0, 0, size.width * progress, size.height);

  @override
  bool shouldReclip(_LeftToRightRectClipper oldClipper) =>
      oldClipper.progress != progress;
}
