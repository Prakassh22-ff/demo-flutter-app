// lib/widgets/main_app_bar.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:puliyadis_app/api/auth_service.dart';

class MainAppBar extends StatefulWidget implements PreferredSizeWidget {
  final String userName;
  final VoidCallback onClockOut;

  const MainAppBar(
      {super.key, required this.userName, required this.onClockOut});

  @override
  State<MainAppBar> createState() => _MainAppBarState();

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}

class _MainAppBarState extends State<MainAppBar> {
  String _locationName = 'Loading...';

  @override
  void initState() {
    super.initState();
    _loadLocationName();
  }

  Future<void> _loadLocationName() async {
    final name = await AuthService().getLocationName();

    if (mounted) {
      setState(() {
        _locationName = name ?? 'Outlet';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: Colors.white,
      elevation: 1,
      shadowColor: Colors.black.withOpacity(0.1),
      actions: [
        // Printer Icon REMOVED from here
        const Spacer(),
        TextButton.icon(
          icon: const Icon(Icons.person_outline, color: Colors.blue),
          label: Text(
            _locationName,
            style: GoogleFonts.poppins(
                color: Colors.black87, fontWeight: FontWeight.bold),
          ),
          onPressed: () {},
        ),
        const SizedBox(width: 10),
        TextButton.icon(
          icon: const Icon(Icons.logout, color: Colors.redAccent),
          label: Text(
            'CLOCK OUT',
            style: GoogleFonts.poppins(
                color: Colors.redAccent, fontWeight: FontWeight.bold),
          ),
          onPressed: widget.onClockOut,
        ),
        const SizedBox(width: 20),
      ],
    );
  }
}
