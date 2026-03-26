// lib/screens/requests_screen.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:puliyadis_app/widgets/wastage/outlet_wastage_dialog.dart';
import 'package:puliyadis_app/api/order_management_service.dart';

class RequestsScreen extends StatefulWidget {
  final Function(String) onNavigate;

  const RequestsScreen({super.key, required this.onNavigate});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  final OrderManagementService _orderService = OrderManagementService();
  int _orderNotificationCount = 0;

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    try {
      // Fetch overdue deliveries and pending payments to act as Reminders
      final overdue = await _orderService.fetchOrders(tab: 'overdue');
      final pendingPayment =
          await _orderService.fetchOrders(tab: 'pending_payment');

      if (mounted) {
        setState(() {
          // Total action-required items
          _orderNotificationCount = overdue.length + pendingPayment.length;
        });
      }
    } catch (e) {
      debugPrint("Error fetching notifications: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Requests & Inventory",
              style: GoogleFonts.inter(
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1D2A3A),
              ),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: GridView.count(
                crossAxisCount:
                    MediaQuery.of(context).size.width > 1200 ? 4 : 3,
                crossAxisSpacing: 24,
                mainAxisSpacing: 24,
                childAspectRatio: 1.4,
                children: [
                  _buildDashboardCard(
                    title: 'Stock Management',
                    icon: Icons.inventory_rounded,
                    color: Colors.blue,
                    onTap: () => widget.onNavigate('/stock-management'),
                  ),
                  _buildDashboardCard(
                    title: 'Order Management',
                    icon: Icons.receipt_long_rounded,
                    color: Colors.orange,
                    badgeCount:
                        _orderNotificationCount, // Notification Badge Added Here
                    onTap: () {
                      widget.onNavigate('/order-management');
                      // Refresh notifications when returning
                      _fetchNotifications();
                    },
                  ),
                  _buildDashboardCard(
                    title: 'RM Request',
                    icon: Icons.science_rounded,
                    color: Colors.teal,
                    onTap: () => widget.onNavigate('/rm-request'),
                  ),
                  _buildDashboardCard(
                    title: 'Daily Essentials',
                    icon: Icons.local_grocery_store_rounded,
                    color: Colors.purple,
                    onTap: () => widget.onNavigate('/daily-usage'),
                  ),
                  _buildDashboardCard(
                    title: 'Wastage Management',
                    icon: Icons.delete_sweep_rounded,
                    color: Colors.redAccent,
                    onTap: () {
                      showDialog(
                        context: context,
                        builder: (_) => const OutletWastageDialog(),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardCard({
    required String title,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
    int badgeCount = 0,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: color.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(icon, size: 36, color: color),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.inter(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF1D2A3A),
                  ),
                ),
              ],
            ),
          ),

          // Badge UI Logic
          if (badgeCount > 0)
            Positioned(
              top: 12,
              right: 12,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Colors.redAccent,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    )
                  ],
                ),
                child: Text(
                  badgeCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
