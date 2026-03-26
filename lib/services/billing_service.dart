// lib/services/billing_service.dart

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:puliyadis_app/models/cart_item.dart';
import 'package:puliyadis_app/models/product_variant.dart';
import 'package:puliyadis_app/database/local_db_helper.dart';

class BillingService with ChangeNotifier {
  static final BillingService instance = BillingService._internal();
  BillingService._internal() {
    _loadLocationFromStorage();
  }

  String? _currentLocationId;
  List<Map<String, dynamic>> _heldBills = [];
  List<Map<String, dynamic>> get heldBills => _heldBills;

  Future<void> _loadLocationFromStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final locId = prefs.getInt('location_id');
    if (locId != null) {
      _currentLocationId = locId.toString();
      await loadHeldBills();
    }
  }

  void onLogin(String locationId) {
    _currentLocationId = locationId;
    loadHeldBills();
  }

  void onLogout() {
    _currentLocationId = null;
    _heldBills.clear();
    notifyListeners();
  }

  Future<void> loadHeldBills() async {
    if (_currentLocationId == null) return;
    final db = await LocalDbHelper.instance.database;
    _heldBills = await db.query('held_bills',
        where: 'location_id = ?',
        whereArgs: [int.parse(_currentLocationId!)],
        orderBy: 'created_at DESC');
    notifyListeners();
  }

  Future<void> holdBill(List<CartItem> items, String? salesmanName) async {
    if (_currentLocationId == null) return;

    final itemsJson = items
        .map((i) => {
              'variant_id': i.variant.id,
              'quantity': i.quantity,
              'price': i.price,
            })
        .toList();

    final db = await LocalDbHelper.instance.database;
    await db.insert('held_bills', {
      'location_id': int.parse(_currentLocationId!),
      'salesman_name': salesmanName ?? '',
      'items_json': jsonEncode(itemsJson),
      'created_at': DateTime.now().toIso8601String(),
    });

    await loadHeldBills();
  }

  Future<void> discardBill(int holdId) async {
    final db = await LocalDbHelper.instance.database;
    await db.delete('held_bills', where: 'id = ?', whereArgs: [holdId]);
    await loadHeldBills();
  }

  Future<List<CartItem>> restoreBill(
      int holdId, String itemsJson, List<ProductVariant> masterVariants) async {
    List<CartItem> restoredCart = [];
    List<dynamic> decodedItems = jsonDecode(itemsJson);

    for (var item in decodedItems) {
      try {
        ProductVariant variant =
            masterVariants.firstWhere((v) => v.id == item['variant_id']);
        restoredCart.add(CartItem(
            variant: variant,
            quantity: item['quantity'],
            initialPrice: item['price']));
      } catch (e) {
        debugPrint("Variant not found while restoring bill.");
      }
    }

    await discardBill(holdId);
    return restoredCart;
  }
}
