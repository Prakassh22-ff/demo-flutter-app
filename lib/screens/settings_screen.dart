import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:puliyadis_app/services/settings_service.dart';
import 'package:puliyadis_app/screens/printer_settings_screen.dart';
import 'package:puliyadis_app/services/sync_service.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  int _pendingBillsCount = 0;
  bool _isSyncing = false;

  @override
  void initState() {
    super.initState();
    _loadPendingCount();
  }

  Future<void> _loadPendingCount() async {
    final count = await SyncService.instance.getPendingBillsCount();
    if (mounted) {
      setState(() {
        _pendingBillsCount = count;
      });
    }
  }

  Future<void> _triggerManualSync() async {
    setState(() => _isSyncing = true);

    bool isOnline = await SyncService.instance.hasGoodNetworkConnection();
    if (!isOnline) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("No internet connection to sync."),
          backgroundColor: Colors.red,
        ));
        setState(() => _isSyncing = false);
      }
      return;
    }

    await SyncService.instance.syncPendingBillsToServer();
    await _loadPendingCount();

    if (mounted) {
      setState(() => _isSyncing = false);
      if (_pendingBillsCount == 0) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text("All offline bills synced successfully!"),
          backgroundColor: Colors.green,
        ));
      } else {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text("$_pendingBillsCount bills still pending. Retrying..."),
          backgroundColor: Colors.orange,
        ));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text("Settings"),
        backgroundColor: const Color(0xFF0D47A1),
        foregroundColor: Colors.white,
      ),
      body: Consumer<SettingsService>(
        builder: (context, settings, child) {
          return ListView(
            padding: const EdgeInsets.all(16.0),
            children: [
              _buildSectionHeader(context, "Offline Sync Status"),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade300)),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Row(
                    children: [
                      Icon(
                        _pendingBillsCount > 0
                            ? Icons.cloud_off
                            : Icons.cloud_done,
                        color: _pendingBillsCount > 0
                            ? Colors.orange
                            : Colors.green,
                        size: 32,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Pending Offline Bills",
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            Text(
                              "$_pendingBillsCount bills waiting to sync to server",
                              style: TextStyle(color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: (_isSyncing || _pendingBillsCount == 0)
                            ? null
                            : _triggerManualSync,
                        icon: _isSyncing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.sync),
                        label: Text(_isSyncing ? "Syncing..." : "Sync Now"),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D47A1),
                          foregroundColor: Colors.white,
                        ),
                      )
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, "Operational Settings"),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade300)),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text("Shift Management"),
                      subtitle: const Text(
                          "Enable shift start/end for counter sales"),
                      secondary: const Icon(Icons.access_time_filled,
                          color: Color(0xFF0D47A1)),
                      value: settings.isShiftManagementEnabled,
                      onChanged: (val) => settings.setShiftManagement(val),
                      activeColor: const Color(0xFF0D47A1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, "Sales Configuration"),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade300)),
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text("Hybrid Billing"),
                      subtitle:
                          const Text("Enable keyboard-driven POS interface"),
                      secondary: const Icon(Icons.keyboard_outlined,
                          color: Color(0xFF0D47A1)),
                      value: settings.isHybridBillingEnabled,
                      onChanged: (val) => settings.setHybridBilling(val),
                      activeColor: const Color(0xFF0D47A1),
                    ),
                    SwitchListTile(
                      title: const Text("Counter Wise Sales"),
                      subtitle: const Text(
                          "Split cart into separate bills based on product counters"),
                      secondary: const Icon(Icons.receipt_long,
                          color: Color(0xFF0D47A1)),
                      value: settings.isCounterSalesEnabled,
                      onChanged: (val) => settings.setCounterSales(val),
                      activeColor: const Color(0xFF0D47A1),
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: const Text("Bill Enter Number"),
                      subtitle: const Text(
                          "Show/Require phone number entry in Counter Sales"),
                      secondary: const Icon(Icons.phone_android_outlined,
                          color: Color(0xFF0D47A1)),
                      value: settings.isPhoneEntryEnabled,
                      onChanged: (val) => settings.setPhoneEntry(val),
                      activeColor: const Color(0xFF0D47A1),
                    ),
                    SwitchListTile(
                      title: const Text("Salesman Selection"),
                      subtitle:
                          const Text("Enable selecting a salesman for billing"),
                      secondary: const Icon(Icons.badge_outlined,
                          color: Color(0xFF0D47A1)),
                      value: settings.isSalesmanSelectionEnabled,
                      onChanged: (val) => settings.setSalesmanSelection(val),
                      activeColor: const Color(0xFF0D47A1),
                    ),
                    SwitchListTile(
                      title: const Text("B2B Billing"),
                      subtitle: const Text("Enable Company GST details entry"),
                      secondary:
                          const Icon(Icons.business, color: Color(0xFF0D47A1)),
                      value: settings.isB2BEnabled,
                      onChanged: (val) => settings.setB2B(val),
                      activeColor: const Color(0xFF0D47A1),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              _buildSectionHeader(context, "Hardware"),
              Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade300)),
                child: ListTile(
                  leading:
                      const Icon(Icons.print_rounded, color: Color(0xFF0D47A1)),
                  title: const Text("Printer Settings"),
                  subtitle: const Text("Configure thermal printer connection"),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                          builder: (context) => const PrinterSettingsScreen()),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildSectionHeader(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0, horizontal: 4.0),
      child: Text(
        title.toUpperCase(),
        style: TextStyle(
          color: Colors.grey.shade600,
          fontWeight: FontWeight.bold,
          fontSize: 13,
          letterSpacing: 1.0,
        ),
      ),
    );
  }
}
