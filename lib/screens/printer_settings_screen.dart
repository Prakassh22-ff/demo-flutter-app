// lib/screens/printer_settings_screen.dart

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:universal_platform/universal_platform.dart';
import 'package:puliyadis_app/services/printer_service.dart';

class PrinterSettingsScreen extends StatefulWidget {
  const PrinterSettingsScreen({super.key});

  @override
  State<PrinterSettingsScreen> createState() => _PrinterSettingsScreenState();
}

class _PrinterSettingsScreenState extends State<PrinterSettingsScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF3F5F9), // Soft modern background
      appBar: AppBar(
        title: const Text(
          "Hardware Setup",
          style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: -0.5),
        ),
        backgroundColor: Colors.transparent,
        foregroundColor: const Color(0xFF1E293B),
        elevation: 0,
        centerTitle: true,
      ),
      body: Consumer<PrinterService>(
        builder: (context, printerService, child) {
          return SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                    maxWidth: 600), // Fixes huge boxes on wide screens
                child: ListView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    _buildActivePrinterCard(printerService),
                    const SizedBox(height: 30),

                    // --- 1. PAPER SIZE SELECTION ---
                    const Text(
                      "PAPER SIZE CONFIGURATION",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _buildPaperSizeSelector(printerService),
                    const SizedBox(height: 30),

                    // --- 2. CONNECTION MODE ---
                    const Text(
                      "CONNECTION MODE",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey,
                        letterSpacing: 1.2,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _buildConnectionGrid(printerService),
                    const SizedBox(height: 30),

                    // --- 3. SCAN BUTTON ---
                    _buildScanAction(printerService),
                    const SizedBox(height: 20),

                    // --- 4. ERROR BANNER ---
                    if (printerService.error != null)
                      _buildErrorBanner(printerService.error!),

                    // --- 5. AVAILABLE DEVICES LIST ---
                    if (printerService.scannedDevices.isNotEmpty ||
                        printerService.isScanning) ...[
                      const Text(
                        "AVAILABLE DEVICES",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey,
                          letterSpacing: 1.2,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _buildDeviceList(printerService),
                    ]
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  // --- WIDGET COMPONENTS ---

  Widget _buildActivePrinterCard(PrinterService service) {
    final bool isConnected = service.savedPrinter != null;

    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        return Transform.scale(
          scale: (isConnected && !service.isConnecting)
              ? _pulseAnimation.value
              : 1.0,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              gradient: isConnected
                  ? const LinearGradient(
                      colors: [Color(0xFF10B981), Color(0xFF059669)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    )
                  : const LinearGradient(
                      colors: [Colors.white, Colors.white],
                    ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: isConnected
                      ? const Color(0xFF10B981).withValues(alpha: 0.3)
                      : Colors.black.withValues(alpha: 0.04),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                )
              ],
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isConnected
                        ? Colors.white.withValues(alpha: 0.2)
                        : const Color(0xFFF1F5F9),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isConnected
                        ? Icons.print_rounded
                        : Icons.print_disabled_rounded,
                    size: 40,
                    color: isConnected ? Colors.white : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  isConnected ? "Printer Connected" : "No Printer Configured",
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color:
                        isConnected ? Colors.white70 : const Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  isConnected
                      ? service.savedPrinter!.name
                      : "Select a mode and scan",
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: isConnected ? Colors.white : const Color(0xFF0F172A),
                  ),
                ),
                if (isConnected) ...[
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _buildOutlinedButton(
                        icon: Icons.receipt_long,
                        label: "Test Print",
                        onTap: () => service.printTestReceipt(),
                      ),
                      const SizedBox(width: 12),
                      _buildOutlinedButton(
                        icon: Icons.link_off,
                        label: "Disconnect",
                        isDanger: true,
                        onTap: () => service.disconnectPrinter(),
                      ),
                    ],
                  )
                ]
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildOutlinedButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isDanger = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: isDanger
              ? Colors.red.withValues(alpha: 0.15)
              : Colors.white.withValues(alpha: 0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDanger
                ? Colors.redAccent.withValues(alpha: 0.5)
                : Colors.white.withValues(alpha: 0.4),
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 16,
              color: isDanger ? Colors.red.shade100 : Colors.white,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: isDanger ? Colors.red.shade100 : Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPaperSizeSelector(PrinterService service) {
    return Row(
      children: [
        Expanded(
          child: _buildSizeOption(
            service: service,
            targetSize: PrinterPaperSize.mm58,
            title: "58 mm",
            subtitle: "Compact Roll",
            icon: Icons.receipt,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: _buildSizeOption(
            service: service,
            targetSize: PrinterPaperSize.mm80,
            title: "80 mm",
            subtitle: "Standard Wide",
            icon: Icons.receipt_long,
          ),
        ),
      ],
    );
  }

  Widget _buildSizeOption({
    required PrinterService service,
    required PrinterPaperSize targetSize,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool isSelected = service.paperSize == targetSize;
    return GestureDetector(
      onTap: () => service.setPaperSize(targetSize),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2563EB) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  )
                ],
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 28,
              color: isSelected ? Colors.white : const Color(0xFF64748B),
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : const Color(0xFF0F172A),
              ),
            ),
            Text(
              subtitle,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w500,
                color: isSelected ? Colors.white70 : const Color(0xFF64748B),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConnectionGrid(PrinterService service) {
    return Wrap(
      spacing: 16,
      runSpacing: 16,
      alignment: WrapAlignment.center,
      children: [
        if (UniversalPlatform.isAndroid || UniversalPlatform.isIOS)
          _buildModeCard(
            service,
            PrinterConnectionType.bluetooth,
            Icons.bluetooth_rounded,
            "Bluetooth",
          ),
        if (UniversalPlatform.isAndroid)
          _buildModeCard(
            service,
            PrinterConnectionType.usb,
            Icons.usb_rounded,
            "USB / OTG",
          ),
        if (UniversalPlatform.isWindows || UniversalPlatform.isMacOS)
          _buildModeCard(
            service,
            PrinterConnectionType.windows,
            Icons.desktop_windows_rounded,
            "Desktop System",
          ),
        _buildModeCard(
          service,
          PrinterConnectionType.network,
          Icons.wifi_rounded,
          "Network / IP",
        ),
        if (UniversalPlatform.isAndroid)
          _buildModeCard(
            service,
            PrinterConnectionType.imin,
            Icons.point_of_sale_rounded,
            "iMin Device",
          ),
      ],
    );
  }

  Widget _buildModeCard(
    PrinterService service,
    PrinterConnectionType type,
    IconData icon,
    String label,
  ) {
    final bool isSelected = service.connectionType == type;
    return GestureDetector(
      onTap: () => service.setConnectionType(type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: 140, // Expanded width slightly
        height:
            120, // Increased height to completely prevent RenderFlex overflow
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFF2563EB) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color:
                isSelected ? const Color(0xFF2563EB) : const Color(0xFFE2E8F0),
            width: 1.5,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: const Color(0xFF2563EB).withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  )
                ]
              : [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 5,
                    offset: const Offset(0, 2),
                  )
                ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 32,
              color: isSelected ? Colors.white : const Color(0xFF64748B),
            ),
            const SizedBox(height: 8),
            // Expanded guarantees the text stays within bounds without bottom overflow!
            Expanded(
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : const Color(0xFF334155),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildScanAction(PrinterService service) {
    return ElevatedButton(
      onPressed: (service.isScanning || service.isConnecting)
          ? null
          : () => service.scanForPrinters(),
      style: ElevatedButton.styleFrom(
        padding: const EdgeInsets.symmetric(vertical: 18),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        elevation: 4,
        shadowColor: const Color(0xFF0F172A).withValues(alpha: 0.4),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      child: service.isScanning
          ? const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    color: Colors.white,
                    strokeWidth: 2,
                  ),
                ),
                SizedBox(width: 12),
                Text(
                  "Searching...",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            )
          : const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.radar),
                SizedBox(width: 10),
                Text(
                  "Scan for Devices",
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
    );
  }

  Widget _buildDeviceList(PrinterService service) {
    if (service.isScanning) {
      return Container(
        height: 150,
        alignment: Alignment.center,
        child: const CircularProgressIndicator(color: Color(0xFF2563EB)),
      );
    }

    return Column(
      children: service.scannedDevices.map((device) {
        final bool isSaved = service.savedPrinter?.address == device.address;

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color:
                  isSaved ? const Color(0xFF10B981) : const Color(0xFFE2E8F0),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.02),
                blurRadius: 5,
                offset: const Offset(0, 2),
              )
            ],
          ),
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                device.type == PrinterConnectionType.bluetooth
                    ? Icons.bluetooth
                    : device.type == PrinterConnectionType.windows
                        ? Icons.desktop_windows_rounded
                        : Icons.usb,
                color: const Color(0xFF475569),
              ),
            ),
            title: Text(
              device.name,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 15,
                color: Color(0xFF0F172A),
              ),
            ),
            subtitle: Text(
              device.address,
              style: const TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
              ),
            ),
            trailing: isSaved
                ? const Icon(Icons.check_circle,
                    color: Color(0xFF10B981), size: 28)
                : ElevatedButton(
                    onPressed: service.isConnecting
                        ? null
                        : () async {
                            final success =
                                await service.connectAndSavePrinter(device);
                            if (success && mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text("Connected Successfully!"),
                                  backgroundColor: Colors.green,
                                ),
                              );
                            }
                          },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFEFF6FF),
                      foregroundColor: const Color(0xFF2563EB),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: service.isConnecting
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text(
                            "Connect",
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                  ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFFECACA)),
      ),
      child: Row(
        children: [
          const Icon(Icons.error_outline_rounded, color: Color(0xFFEF4444)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              error,
              style: const TextStyle(
                color: Color(0xFF991B1B),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
