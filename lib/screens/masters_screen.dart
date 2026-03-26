// lib/screens/masters_screen.dart

import 'package:flutter/material.dart';
import 'package:puliyadis_app/screens/counter_assign_screen.dart';
import 'package:puliyadis_app/screens/counter_master_screen.dart';
import 'package:puliyadis_app/widgets/category_management_dialog.dart';
import 'package:puliyadis_app/screens/table_master_screen.dart';
import 'package:puliyadis_app/screens/salesman_master_screen.dart';

class MastersScreen extends StatelessWidget {
  const MastersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const Color primaryColor = Color(0xFF0D47A1);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text("Masters"),
        backgroundColor: primaryColor,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: GridView.count(
          crossAxisCount: MediaQuery.of(context).size.width > 900 ? 4 : 2,
          crossAxisSpacing: 16,
          mainAxisSpacing: 16,
          childAspectRatio: 1.3,
          children: [
            // --- Category Master Card ---
            _buildMasterCard(
              context,
              title: "Category Master",
              icon: Icons.category_outlined,
              color: Colors.orange,
              onTap: () {
                showDialog(
                  context: context,
                  barrierDismissible: false,
                  builder: (context) => const CategoryManagementDialog(),
                );
              },
            ),

            // --- Guest Type Master Card ---
            _buildMasterCard(
              context,
              title: "Guest Types",
              icon: Icons.person_add_alt_1,
              color: Colors.purple,
              onTap: () {
                Navigator.of(context).pushNamed('/guest-master');
              },
            ),

            // --- Table Master Card ---
            _buildMasterCard(
              context,
              title: "Table Master",
              icon: Icons.table_restaurant,
              color: Colors.teal,
              onTap: () {
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const TableMasterScreen()));
              },
            ),

            // --- Salesman Master Card ---
            _buildMasterCard(
              context,
              title: "Salesman Master",
              icon: Icons.badge_outlined,
              color: Colors.redAccent,
              onTap: () {
                Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const SalesmanMasterScreen()));
              },
            ),
            _buildMasterCard(
              context,
              title: "Counter Master",
              icon: Icons.storefront,
              color: Colors.indigo,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const CounterMasterScreen())),
            ),
            _buildMasterCard(
              context,
              title: "Assign Counters",
              icon: Icons.assignment_turned_in,
              color: Colors.blueGrey,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const CounterAssignScreen())),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMasterCard(BuildContext context,
      {required String title,
      required IconData icon,
      required Color color,
      required VoidCallback onTap}) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: color.withAlpha(25),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, size: 40, color: color),
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
