// lib/widgets/main_sidebar.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/api/order_management_service.dart';
import 'package:puliyadis_app/api/raw_material_service.dart';
import 'package:puliyadis_app/services/settings_service.dart';

class MainSidebar extends StatefulWidget {
  final String currentRoute;
  final Function(String) onNavigate;
  final Function() onProfile;
  final Function() onClockOut;
  final bool showProfileAndClockOut;

  const MainSidebar({
    super.key,
    required this.currentRoute,
    required this.onNavigate,
    required this.onProfile,
    required this.onClockOut,
    this.showProfileAndClockOut = true,
  });

  @override
  State<MainSidebar> createState() => _MainSidebarState();
}

class _MainSidebarState extends State<MainSidebar> {
  int _orderBadgeCount = 0;
  int _rmBadgeCount = 0;

  final OrderManagementService _orderService = OrderManagementService();
  final RawMaterialService _rmService = RawMaterialService();

  @override
  void initState() {
    super.initState();
    _fetchBadgeCount();
  }

  Future<void> _fetchBadgeCount() async {
    final orderCount = await _orderService.fetchTodayPendingCount();
    final rmCount = await _rmService.getActionableCount();
    if (mounted) {
      setState(() {
        _orderBadgeCount = orderCount;
        _rmBadgeCount = rmCount;
      });
    }
  }

  int get _totalRequestsBadge => _orderBadgeCount + _rmBadgeCount;

  @override
  Widget build(BuildContext context) {
    const Color primaryColor = Color(0xFF1565C0); // Blue 800
    final settings = Provider.of<SettingsService>(context);

    return Container(
      width: 100,
      decoration: BoxDecoration(
        color: primaryColor,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 8,
              offset: const Offset(2, 0))
        ],
      ),
      child: Column(
        children: [
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8.0, 20.0, 8.0, 12.0),
              child: Center(
                child: Container(
                  height: 60,
                  width: 60,
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(100.0)),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(100.0),
                    child: Padding(
                      padding: const EdgeInsets.all(6.0),
                      child: Image.asset('assets/RTS.jpg',
                          fit: BoxFit.contain,
                          errorBuilder: (c, e, s) => const Icon(Icons.business,
                              size: 30, color: Color(0xFF1565C0))),
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Divider(
              color: Colors.white24, height: 1, indent: 16, endIndent: 16),
          const SizedBox(height: 8),

          // --- FIX: RE-ADDED SingleChildScrollView TO HANDLE OVERFLOW ---
          Expanded(
            child: SingleChildScrollView(
              // This will allow scrolling if needed
              child: Column(
                children: [
                  _buildNavItem(
                      icon: Icons.point_of_sale_rounded,
                      text: 'Billing',
                      route: '/billing'),
                  if (settings.isHybridBillingEnabled)
                    _buildNavItem(
                      icon: Icons.keyboard,
                      text: 'Hybrid POS',
                      route: '/hybrid-billing',
                    ),
                  _buildNavItem(
                      icon: Icons.sync_alt_rounded,
                      text: 'Transfer',
                      route: '/transfer-history'),
                  _buildNavItemWithBadge(
                    icon: Icons.inventory_2_rounded,
                    text: 'Requests',
                    route: '/requests',
                    badgeCount: _totalRequestsBadge,
                  ),
                  _buildNavItem(
                      icon: Icons.how_to_reg_rounded,
                      text: 'Attendance',
                      route: '/attendance-dashboard'),
                  _buildNavItem(
                      icon: Icons.bar_chart_rounded,
                      text: 'Reports',
                      route: '/reports'),
                  _buildNavItem(
                      icon: Icons.monetization_on_rounded,
                      text: 'Expenses',
                      route: '/expenses'),
                  _buildNavItem(
                      icon: Icons.apps_rounded,
                      text: 'Masters',
                      route: '/masters'),
                  _buildNavItem(
                      icon: Icons.settings_rounded,
                      text: 'Settings',
                      route: '/settings'),
                ],
              ),
            ),
          ),

          if (widget.showProfileAndClockOut) ...[
            const Divider(
                color: Colors.white24, height: 1, indent: 16, endIndent: 16),
            const SizedBox(height: 4),
            _buildNavItem(
                icon: Icons.exit_to_app_rounded,
                text: 'Clock Out',
                route: '/clock-out',
                onTap: widget.onClockOut),
            const SizedBox(height: 8),
          ]
        ],
      ),
    );
  }

  Widget _buildNavItem(
      {required IconData icon,
      required String text,
      required String route,
      VoidCallback? onTap}) {
    bool isSelected = widget.currentRoute == route ||
        (widget.currentRoute == '/dashboard' && route == '/billing') ||
        (route == '/requests' &&
            (widget.currentRoute == '/order-management' ||
                widget.currentRoute == '/rm-request' ||
                widget.currentRoute == '/daily-usage' ||
                widget.currentRoute == '/stock-management')) ||
        (route == '/attendance-dashboard' &&
            (widget.currentRoute == '/attendance-entry' ||
                widget.currentRoute == '/attendance-report'));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
      child: Material(
        color: isSelected
            ? Colors.black.withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8.0),
        child: InkWell(
          onTap: onTap ?? () => widget.onNavigate(route),
          borderRadius: BorderRadius.circular(8.0),
          child: Container(
            height: 70, // Slightly increased height for better spacing
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 26, color: Colors.white),
                const SizedBox(height: 6),
                Text(text,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildNavItemWithBadge(
      {required IconData icon,
      required String text,
      required String route,
      required int badgeCount,
      VoidCallback? onTap}) {
    bool isSelected = widget.currentRoute == route ||
        (route == '/requests' &&
            (widget.currentRoute == '/order-management' ||
                widget.currentRoute == '/rm-request' ||
                widget.currentRoute == '/daily-usage' ||
                widget.currentRoute == '/stock-management'));

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
      child: Material(
        color: isSelected
            ? Colors.black.withValues(alpha: 0.15)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(8.0),
        child: InkWell(
          onTap: onTap ?? () => widget.onNavigate(route),
          borderRadius: BorderRadius.circular(8.0),
          child: Container(
            height: 70, // Matched height
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(icon, size: 26, color: Colors.white),
                    if (badgeCount > 0)
                      Positioned(
                        right: -8,
                        top: -6,
                        child: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                              color: Colors.redAccent, shape: BoxShape.circle),
                          child: Text(badgeCount.toString(),
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.bold)),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(text,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: const TextStyle(
                        fontSize: 10,
                        color: Colors.white,
                        fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
