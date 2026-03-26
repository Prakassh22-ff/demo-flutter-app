// lib/services/update_service.dart

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:universal_platform/universal_platform.dart';

class UpdateService extends ChangeNotifier {
  final String _androidUrl =
      'https://play.google.com/store/apps/details?id=com.example.puliyadis_app';
  final String _iosUrl =
      'https://apps.apple.com/app/your-app-name/idYOUR_APP_ID';
  final String _versionCheckUrl =
      'http://your-server.com/api/app-version'; // Replace with your actual version check URL

  Future<void> checkForUpdates(BuildContext context,
      {bool isMandatory = false}) async {
    if (kIsWeb) {
      print("Update check skipped on web platform.");
      return;
    }

    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version;

      final response = await http.get(Uri.parse(_versionCheckUrl));
      if (response.statusCode == 200) {
        final jsonResponse = json.decode(response.body);
        final latestVersion = UniversalPlatform.isAndroid
            ? jsonResponse['android_latest']
            : jsonResponse['ios_latest'];

        if (_isNewerVersion(latestVersion, currentVersion)) {
          _showUpdateDialog(context, isMandatory);
        }
      }
    } catch (e) {
      print("Could not check for updates: $e");
    }
  }

  bool _isNewerVersion(String latestVersion, String currentVersion) {
    final latestParts = latestVersion.split('.').map(int.parse).toList();
    final currentParts = currentVersion.split('.').map(int.parse).toList();

    for (int i = 0; i < latestParts.length; i++) {
      if (i >= currentParts.length) return true;
      if (latestParts[i] > currentParts[i]) return true;
      if (latestParts[i] < currentParts[i]) return false;
    }
    return false;
  }

  void _showUpdateDialog(BuildContext context, bool isMandatory) {
    const primaryColor = Color(0xFF0D47A1); // THEME UPDATE

    showDialog(
      context: context,
      barrierDismissible: !isMandatory,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Update Available"),
          content: const Text(
              "A new version of the app is available. Please update to continue."),
          actions: <Widget>[
            if (!isMandatory)
              TextButton(
                child: const Text("Later"),
                onPressed: () {
                  Navigator.of(context).pop();
                },
              ),
            // THEME UPDATE: Styled the primary action button
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: primaryColor,
                foregroundColor: Colors.white,
              ),
              child: const Text("Update Now"),
              onPressed: () {
                _launchURL(UniversalPlatform.isAndroid ? _androidUrl : _iosUrl);
              },
            ),
          ],
        );
      },
    );
  }

  void _launchURL(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      throw 'Could not launch $url';
    }
  }
}