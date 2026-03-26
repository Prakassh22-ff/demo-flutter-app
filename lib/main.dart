// lib/main.dart

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:puliyadis_app/screens/hybrid_billing_screen.dart';

import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:puliyadis_app/screens/home_screen.dart';
import 'package:puliyadis_app/screens/login_screen.dart';
import 'package:puliyadis_app/screens/initialization_screen.dart';
import 'package:puliyadis_app/screens/products_screen.dart';
import 'package:puliyadis_app/screens/expense_screen.dart';
import 'package:puliyadis_app/screens/settings_screen.dart';
import 'package:puliyadis_app/screens/masters_screen.dart';
import 'package:puliyadis_app/screens/guest_type_master_screen.dart';

// --- ATTENDANCE ROUTING ---
import 'package:puliyadis_app/screens/attendance/attendance_entry_screen.dart';
import 'package:puliyadis_app/screens/attendance/attendance_report_screen.dart';

// --- NEW GROUP DASHBOARD ROUTES ---
import 'package:puliyadis_app/screens/requests_screen.dart';
import 'package:puliyadis_app/screens/attendance_dashboard_screen.dart';

import 'package:puliyadis_app/services/billing_service.dart';
import 'package:puliyadis_app/services/printer_service.dart';
import 'package:puliyadis_app/services/update_service.dart';
import 'package:puliyadis_app/services/settings_service.dart';
import 'package:puliyadis_app/services/shift_service.dart';
import 'package:puliyadis_app/api/category_service.dart';
import 'package:puliyadis_app/api/stock_service.dart';
import 'package:puliyadis_app/screens/order_management_screen.dart';
import 'package:puliyadis_app/screens/rm_request_screen.dart';
import 'package:puliyadis_app/services/sync_service.dart';

void main() async {
  runZonedGuarded(() async {
    print("DEBUG: Application Starting...");
    WidgetsFlutterBinding.ensureInitialized();
    print("DEBUG: Flutter Initialized.");

    if (!kIsWeb &&
        (Platform.isWindows || Platform.isLinux || Platform.isMacOS)) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      print("DEBUG: SQLite initialized for Desktop.");
    }

    await SyncService.initDir();

    Timer.periodic(const Duration(seconds: 30), (timer) {
      SyncService.instance.syncPendingBillsToServer();
    });

    runApp(const MyApp());
    print("DEBUG: runApp called.");
  }, (error, stack) {
    print("CRITICAL ERROR in main: $error");
    print(stack);
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    print("DEBUG: MyApp.build called.");
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => BillingService.instance),
        ChangeNotifierProvider(create: (_) => PrinterService()),
        ChangeNotifierProvider(create: (_) => SettingsService()),
        ChangeNotifierProvider(create: (_) => ShiftService()),
        Provider(create: (_) => UpdateService()),
        Provider(create: (_) => CategoryService()),
        Provider(create: (_) => StockService()),
      ],
      child: MaterialApp(
        title: 'Puliyadis App',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primarySwatch: Colors.blue,
          textTheme: GoogleFonts.poppinsTextTheme(),
          useMaterial3: true,
        ),
        routes: {
          '/': (context) => const InitializationScreen(),
          '/login': (context) => const LoginScreen(),
          '/dashboard': (context) => const HomeScreen(),
          '/products': (context) => const ProductsScreen(),
          '/settings': (context) => const SettingsScreen(),
          '/masters': (context) => const MastersScreen(),

          // These sub-routes are technically handled inside HomeScreen,
          // but we declare them here for proper fallback handling.
          '/requests': (context) => RequestsScreen(
              onNavigate: (route) => Navigator.pushNamed(context, route)),
          '/attendance-dashboard': (context) => AttendanceDashboardScreen(
              onNavigate: (route) => Navigator.pushNamed(context, route)),

          '/order-management': (context) => const OrderManagementScreen(),
          '/rm-request': (context) => const RmRequestScreen(),
          '/guest-master': (context) => const GuestTypeMasterScreen(),
          '/hybrid-billing': (context) => const HybridBillingScreen(),
          '/attendance-entry': (context) => const AttendanceEntryScreen(),
          '/attendance-report': (context) => const AttendanceReportScreen(),
        },
        initialRoute: '/',
      ),
    );
  }
}
