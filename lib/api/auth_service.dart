// lib/api/auth_service.dart

import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import 'package:puliyadis_app/models/location.dart';
import 'package:puliyadis_app/api/dio_client.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';
import 'package:puliyadis_app/services/sync_service.dart';

class AuthService {
  final Dio _dio = DioClient.dio;

  String _hashPassword(String password) {
    var bytes = utf8.encode(password);
    return sha256.convert(bytes).toString();
  }

  Future<String?> login(String username, String password) async {
    try {
      debugPrint("Attempting Online Login to Laravel API...");

      // 1. ALWAYS TRY ONLINE LOGIN FIRST (Ignores buggy Windows Wi-Fi detectors)
      final response = await _dio.post(
        '/outlet/login',
        data: {'username': username, 'password': password},
        options: Options(
          sendTimeout: const Duration(seconds: 10),
          receiveTimeout: const Duration(seconds: 10),
        ),
      );

      if (response.statusCode == 200) {
        final responseData = response.data;
        if (responseData['location'] != null && responseData['token'] != null) {
          final location = Location.fromJson(responseData['location']);
          final token = responseData['token'] as String;

          final prefs = await SharedPreferences.getInstance();
          await prefs.setInt('location_id', location.id);
          await prefs.setString('location_name', location.name);
          await prefs.setString('auth_token', token);
          await prefs.setString('username', username);

          // SAVE TO LOCAL DB FOR OFFLINE USE LATER
          final db = await LocalDbHelper.instance.database;
          await db.insert(
              'users',
              {
                'username': username,
                'password_hash': _hashPassword(password),
                'location_id': location.id,
                'location_name': location.name,
                'token': token
              },
              conflictAlgorithm: ConflictAlgorithm.replace);

          // TRIGGER INITIAL SYNC (Download products, bill numbers, etc)
          SyncService.instance.fetchLatestBillNumber(location.id);

          debugPrint(
              "Online Login successful. Stored Location ID: ${location.id}");
          return null; // Success
        }
        return "Login response is missing required data.";
      }
      return "An unknown server error occurred.";
    } on DioException catch (e) {
      // 2. IF NETWORK FAILS, FALLBACK TO OFFLINE LOGIN
      debugPrint("DioException Caught: ${e.type}");

      if (e.response != null) {
        // The server was reached, but it rejected the login (e.g., Wrong Password 401)
        return e.response?.data['message'] ?? 'Invalid username or password.';
      } else {
        // The server could not be reached (No internet, Timeout, Server Offline)
        debugPrint("Server unreachable. Falling back to offline mode.");
        return await _offlineLoginFallback(username, password);
      }
    } catch (e) {
      debugPrint("Unknown error: $e");
      return await _offlineLoginFallback(username, password);
    }
  }

  // --- DEDICATED OFFLINE LOGIN FUNCTION ---
  Future<String?> _offlineLoginFallback(
      String username, String password) async {
    try {
      final db = await LocalDbHelper.instance.database;
      final hashedPwd = _hashPassword(password);

      final List<Map<String, dynamic>> users = await db.query(
        'users',
        where: 'username = ? AND password_hash = ?',
        whereArgs: [username, hashedPwd],
      );

      if (users.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setInt('location_id', users.first['location_id']);
        await prefs.setString('location_name', users.first['location_name']);
        await prefs.setString('auth_token', users.first['token']);
        await prefs.setString('username', username);

        debugPrint("Offline Login successful.");
        return null; // Success
      }
      return "Network offline. No local profile found. First login requires internet.";
    } catch (e) {
      return "Database error during offline login.";
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
  }

  Future<String?> getLocationName() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('location_name');
  }

  Future<int?> getLocationId() async {
    final prefs = await SharedPreferences.getInstance();
    final locationId = prefs.getInt('location_id');
    return locationId;
  }

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('auth_token');
    return token;
  }

  Future<String?> getUsername() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('username');
  }
}
