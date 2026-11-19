import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class HomeNavBar extends StatelessWidget {
  final int currentIndex;
  final Function(int index)? onTabSelected;
  final VoidCallback? onLogout;
  final bool isSuperAdmin;
  final VoidCallback? onToolboxSelected;

  const HomeNavBar({
    super.key,
    this.currentIndex = 0,
    this.onTabSelected,
    this.onLogout,
    this.isSuperAdmin = true,
    this.onToolboxSelected,
  });

  static const Color _activePink = Color(0xFFE11D48);
  static const Color _inactiveSlate = Color(0xFF64748B);

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final itemWidth = isSuperAdmin ? (screenWidth / 5) : (screenWidth / 4);

    final List<_NavItemData> navItems = isSuperAdmin
        ? [
            _NavItemData(
              index: 0,
              label: 'Home',
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              onTap: () => onTabSelected?.call(0),
            ),
            _NavItemData(
              index: 1,
              label: 'Projects',
              icon: Icons.domain_outlined,
              activeIcon: Icons.domain_rounded,
              onTap: () => onTabSelected?.call(1),
            ),
            _NavItemData(
              index: 2,
              label: 'Users',
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              onTap: () => onTabSelected?.call(2),
            ),
            _NavItemData(
              index: 3,
              label: 'Roles',
              icon: Icons.badge_outlined,
              activeIcon: Icons.badge_rounded,
              onTap: () => onTabSelected?.call(3),
            ),
            _NavItemData(
              index: 4,
              label: 'Permits',
              icon: Icons.assignment_outlined,
              activeIcon: Icons.assignment_rounded,
              onTap: () => onTabSelected?.call(4),
            ),
            _NavItemData(
              index: 5,
              label: 'Subcons',
              icon: Icons.people_outline_rounded,
              activeIcon: Icons.people_rounded,
              onTap: () => onTabSelected?.call(5),
            ),
            _NavItemData(
              index: 6,
              label: 'More',
              icon: Icons.grid_view_outlined,
              activeIcon: Icons.grid_view_rounded,
              onTap: () => onTabSelected?.call(6),
            ),
            _NavItemData(
              index: 7,
              label: 'Profile',
              icon: Icons.account_circle_outlined,
              activeIcon: Icons.account_circle_rounded,
              onTap: () => onTabSelected?.call(7),
            ),
            _NavItemData(
              index: 8,
              label: 'Sign Out',
              icon: Icons.logout_rounded,
              activeIcon: Icons.logout_rounded,
              onTap: () {
                if (onLogout != null) {
                  onLogout!();
                } else {
                  onTabSelected?.call(8);
                }
              },
            ),
          ]
        : [
            _NavItemData(
              index: 0,
              label: 'Home',
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              onTap: () => onTabSelected?.call(0),
            ),
            _NavItemData(
              index: 10,
              label: 'Toolbox',
              icon: Icons.groups_outlined,
              activeIcon: Icons.groups_rounded,
              onTap: () {
                if (onToolboxSelected != null) {
                  onToolboxSelected!();
                }
              },
            ),
            _NavItemData(
              index: 7,
              label: 'Profile',
              icon: Icons.account_circle_outlined,
              activeIcon: Icons.account_circle_rounded,
              onTap: () => onTabSelected?.call(7),
            ),
            _NavItemData(
              index: 8,
              label: 'Sign Out',
              icon: Icons.logout_rounded,
              activeIcon: Icons.logout_rounded,
              onTap: () {
                if (onLogout != null) {
                  onLogout!();
                } else {
                  onTabSelected?.call(8);
                }
              },
            ),
          ];

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFE2E8F0), width: 1.1),
        ),
        boxShadow: [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: ScrollConfiguration(
            behavior: const ScrollBehavior().copyWith(overscroll: false),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const ClampingScrollPhysics(),
              child: Row(
                children: navItems.map((item) {
                  return SizedBox(
                    width: itemWidth,
                    child: _buildNavItem(
                      index: item.index,
                      label: item.label,
                      icon: item.icon,
                      activeIcon: item.activeIcon,
                      onTap: item.onTap,
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required int index,
    required String label,
    required IconData icon,
    required IconData activeIcon,
    required VoidCallback onTap,
  }) {
    final bool isSelected = currentIndex == index;

    return InkWell(
      onTap: onTap,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Top active pink line indicator
          Container(
            height: 3,
            width: 32,
            decoration: BoxDecoration(
              color: isSelected ? _activePink : Colors.transparent,
              borderRadius: const BorderRadius.only(
                bottomLeft: Radius.circular(2),
                bottomRight: Radius.circular(2),
              ),
            ),
          ),

          const Spacer(),

          // Tab Icon
          Icon(
            isSelected ? activeIcon : icon,
            color: isSelected ? _activePink : _inactiveSlate,
            size: 23,
          ),
          const SizedBox(height: 3),

          // Tab Label
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              color: isSelected ? _activePink : _inactiveSlate,
              fontSize: 11,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),

          const SizedBox(height: 6),
        ],
      ),
    );
  }
}

class _NavItemData {
  final int index;
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final VoidCallback onTap;

  _NavItemData({
    required this.index,
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.onTap,
  });
}
