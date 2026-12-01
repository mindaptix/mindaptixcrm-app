import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class ModernNavItem {
  const ModernNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.color,
    this.badge,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Color color;
  final Widget? badge;
}

class ModernFloatingNavBar extends StatelessWidget {
  const ModernFloatingNavBar({
    required this.selectedIndex,
    required this.onItemSelected,
    this.isCheckedIn = false,
    super.key,
  });

  final int selectedIndex;
  final ValueChanged<int> onItemSelected;
  final bool isCheckedIn;

  static const List<ModernNavItem> _items = [
    ModernNavItem(
      label: 'Home',
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.space_dashboard_rounded,
      color: Color(0xFF6D28D9),
    ),
    ModernNavItem(
      label: 'Tasks',
      icon: Icons.assignment_outlined,
      selectedIcon: Icons.assignment_rounded,
      color: Color(0xFF6D28D9),
    ),
    ModernNavItem(
      label: 'Attendance',
      icon: Icons.how_to_reg_outlined,
      selectedIcon: Icons.how_to_reg_rounded,
      color: Color(0xFF6D28D9),
    ),
    ModernNavItem(
      label: 'Leaves',
      icon: Icons.beach_access_outlined,
      selectedIcon: Icons.beach_access_rounded,
      color: Color(0xFF6D28D9),
    ),
    ModernNavItem(
      label: 'Profile',
      icon: Icons.account_circle_outlined,
      selectedIcon: Icons.account_circle_rounded,
      color: Color(0xFF6D28D9),
    ),
  ];

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(32),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
          child: Container(
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(32),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.8),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF111111).withValues(alpha: 0.08),
                  blurRadius: 28,
                  offset: const Offset(0, 10),
                ),
                BoxShadow(
                  color: const Color(0xFF6D28D9).withValues(alpha: 0.06),
                  blurRadius: 14,
                  offset: const Offset(0, 3),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: List.generate(_items.length, (index) {
                final item = _items[index];
                final isSelected = selectedIndex == index;
                final isAttendance = index == 2;

                return _NavBarItemWidget(
                  item: item,
                  isSelected: isSelected,
                  isAttendance: isAttendance,
                  isCheckedIn: isCheckedIn,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    onItemSelected(index);
                  },
                );
              }),
            ),
          ),
        ),
      ),
    ),
  );
}

class _NavBarItemWidget extends StatelessWidget {
  const _NavBarItemWidget({
    required this.item,
    required this.isSelected,
    required this.isAttendance,
    required this.isCheckedIn,
    required this.onTap,
  });

  final ModernNavItem item;
  final bool isSelected;
  final bool isAttendance;
  final bool isCheckedIn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    behavior: HitTestBehavior.opaque,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.symmetric(
        horizontal: isSelected ? 14 : 10,
        vertical: 8,
      ),
      decoration: BoxDecoration(
        color: isSelected ? item.color : Colors.transparent,
        borderRadius: BorderRadius.circular(24),
        boxShadow: isSelected
            ? [
                BoxShadow(
                  color: item.color.withValues(alpha: 0.28),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ]
            : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon with live badge
          Stack(
            clipBehavior: Clip.none,
            children: [
              Icon(
                isSelected ? item.selectedIcon : item.icon,
                size: 20,
                color: isSelected ? Colors.white : const Color(0xFF525252),
              ),
              if (isAttendance && isCheckedIn)
                Positioned(
                  top: -2,
                  right: -3,
                  child: Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: const Color(0xFF6D28D9),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isSelected ? item.color : Colors.white,
                        width: 1.5,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF6D28D9).withValues(alpha: 0.6),
                          blurRadius: 4,
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          // Animated label expansion on selection
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 240),
            crossFadeState: isSelected
                ? CrossFadeState.showFirst
                : CrossFadeState.showSecond,
            firstChild: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text(
                item.label,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 0.2,
                ),
              ),
            ),
            secondChild: const SizedBox.shrink(),
          ),
        ],
      ),
    ),
  );
}
