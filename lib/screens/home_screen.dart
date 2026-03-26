// lib/screens/home_screen.dart

import 'package:flutter/material.dart';
import 'package:puliyadis_app/api/auth_service.dart';
import 'package:puliyadis_app/screens/billing_screen.dart';
import 'package:puliyadis_app/screens/printer_settings_screen.dart';
import 'package:puliyadis_app/screens/sales_report_screen.dart';
import 'package:puliyadis_app/screens/stock_management_screen.dart';
import 'package:puliyadis_app/screens/expense_screen.dart';
import 'package:puliyadis_app/screens/transfer_history_screen.dart';
import 'package:puliyadis_app/screens/products_screen.dart';
import 'package:puliyadis_app/screens/settings_screen.dart';
import 'package:puliyadis_app/screens/attendance/attendance_entry_screen.dart';
import 'package:puliyadis_app/screens/attendance/attendance_report_screen.dart';
import 'package:puliyadis_app/screens/masters_screen.dart';
import 'package:puliyadis_app/widgets/main_app_bar.dart';
import 'package:puliyadis_app/widgets/main_sidebar.dart';
import 'package:puliyadis_app/screens/order_management_screen.dart';
import 'package:puliyadis_app/screens/rm_request_screen.dart';
import 'package:puliyadis_app/screens/daily_usage_screen.dart';
import 'package:puliyadis_app/screens/hybrid_billing_screen.dart';

// --- IMPORTS FOR NEW GROUPED SCREENS ---
import 'package:puliyadis_app/screens/requests_screen.dart';
import 'package:puliyadis_app/screens/attendance_dashboard_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _currentRoute = '/dashboard';
  final AuthService _authService = AuthService();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String _userName = 'User';
  String _locationName = 'PULIYADIS POS';

  @override
  void initState() {
    super.initState();
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final name = await _authService.getUsername();
    final location = await _authService.getLocationName();

    if (mounted) {
      setState(() {
        _userName = name ?? 'User';
        _locationName = location ?? 'Outlet';
      });
    }
  }

  void _navigateTo(String route) {
    if (_currentRoute == route) return;
    setState(() {
      _currentRoute = route;
    });
  }

  void _logout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil('/login', (Route<dynamic> route) => false);
    }
  }

  void _onProfile() {
    _navigateTo('/profile');
  }

  void _onClockOut() {
    _logout();
  }

  // --- FIX: Dynamic Screen Getter to pass _navigateTo down to new Dashboards ---
  Widget _getScreen(String route) {
    switch (route) {
      case '/dashboard':
      case '/billing':
        return const BillingScreen();
      case '/hybrid-billing':
        return const HybridBillingScreen();
      case '/transfer-history':
        return const TransferHistoryScreen();
      case '/requests':
        return RequestsScreen(onNavigate: _navigateTo); // NEW
      case '/attendance-dashboard':
        return AttendanceDashboardScreen(onNavigate: _navigateTo); // NEW
      case '/stock-management':
        return const StockManagementScreen();
      case '/order-management':
        return const OrderManagementScreen();
      case '/rm-request':
        return const RmRequestScreen();
      case '/daily-usage':
        return const DailyUsageScreen();
      case '/attendance-entry':
        return const AttendanceEntryScreen();
      case '/attendance-report':
        return const AttendanceReportScreen();
      case '/reports':
        return const SalesReportScreen();
      case '/expenses':
        return const ExpenseScreen();
      case '/masters':
        return const MastersScreen();
      case '/settings':
        return const SettingsScreen();
      case '/products':
        return const ProductsScreen();
      case '/printer-settings':
        return const PrinterSettingsScreen();
      case '/profile':
        return const Center(child: Text("User Profile Screen Placeholder"));
      default:
        return const Center(child: Text("Screen not found"));
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const double kLargeScreenThreshold = 900.0;
        final bool isLargeScreen =
            constraints.maxWidth >= kLargeScreenThreshold;

        return Scaffold(
          key: _scaffoldKey,
          drawer: isLargeScreen ? null : _buildMobileDrawer(context),
          body: Row(
            children: [
              if (isLargeScreen)
                MainSidebar(
                  currentRoute: _currentRoute,
                  onNavigate: _navigateTo,
                  onProfile: _onProfile,
                  onClockOut: _onClockOut,
                  showProfileAndClockOut: false,
                ),
              Expanded(
                child: Column(
                  children: [
                    isLargeScreen
                        ? MainAppBar(
                            userName: _userName,
                            onClockOut: _onClockOut,
                          )
                        : AppBar(
                            leading: IconButton(
                              icon: const Icon(Icons.menu),
                              onPressed: () =>
                                  _scaffoldKey.currentState?.openDrawer(),
                            ),
                            title: Text(
                              _locationName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                                color: Color(0xFF1D2A3A),
                              ),
                            ),
                            backgroundColor: Colors.white,
                            foregroundColor: const Color(0xFF1D2A3A),
                            elevation: 1,
                            actions: [
                              IconButton(
                                icon: const Icon(Icons.logout,
                                    color: Colors.redAccent),
                                tooltip: "Clock Out",
                                onPressed: _onClockOut,
                              ),
                              const SizedBox(width: 8),
                            ],
                          ),
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 200),
                        child: Container(
                          key: ValueKey<String>(_currentRoute),
                          child: _getScreen(_currentRoute),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMobileDrawer(BuildContext context) {
    return Drawer(
      width: 100, // Slim Drawer Width
      backgroundColor: const Color(0xFF1565C0),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(0)),
      ),
      child: MainSidebar(
        currentRoute: _currentRoute,
        onNavigate: (route) {
          Navigator.of(context).pop();
          _navigateTo(route);
        },
        onProfile: () {
          Navigator.of(context).pop();
          _onProfile();
        },
        onClockOut: () {
          Navigator.of(context).pop();
          _onClockOut();
        },
        showProfileAndClockOut: true,
      ),
    );
  }
}
