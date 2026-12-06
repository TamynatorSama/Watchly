import 'package:flutter/material.dart';
import 'package:movie_streaming_app/screens/discover_screen.dart';
import 'package:movie_streaming_app/screens/home_screen.dart';
import 'package:movie_streaming_app/screens/profile_screen.dart';
import 'package:movie_streaming_app/screens/search_screen.dart';
import '../core/theme.dart';

class MainNavigation extends StatefulWidget {
  const MainNavigation({super.key});

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const HomeScreen(),
    const DiscoverScreen(),
    const SearchScreen(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: _screens),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppTheme.backgroundMain,
          border: Border(
            top: BorderSide(
              color: Colors.white.withValues(alpha: 0.08),
              width: 0.5,
            ),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildNavItem(0, Icons.home_outlined, Icons.home_rounded),
                _buildNavItem(1, Icons.explore_outlined, Icons.explore),
                _buildNavItem(2, Icons.search_rounded, Icons.search_rounded),
                _buildNavItem(
                  3,
                  Icons.person_outline_rounded,
                  Icons.person_rounded,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, IconData activeIcon) {
    final isSelected = _currentIndex == index;

    return GestureDetector(
      onTap: () => setState(() => _currentIndex = index),
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 56,
        height: 40,
        child: Icon(
          isSelected ? activeIcon : icon,
          color: isSelected
              ? Colors.white
              : Colors.white.withValues(alpha: 0.4),
          size: 26,
        ),
      ),
    );
  }
}
