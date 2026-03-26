import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SettingsService with ChangeNotifier {
  static const String _keyPhoneEntry = 'enable_phone_entry';
  static const String _keyShiftManagement = 'enable_shift_management';
  static const String _keySalesmanSelection = 'enable_salesman_selection';
  static const String _keyHybridBilling = 'enable_hybrid_billing';
  static const String _keyCounterSales = 'enable_counter_sales';

  bool _isShiftManagementEnabled = false;
  bool _isSalesmanSelectionEnabled = false;
  bool _isPhoneEntryEnabled = true;
  bool _isB2BEnabled = false;
  bool _isHybridBillingEnabled = false;
  bool _isCounterSalesEnabled = false;

  bool get isCounterSalesEnabled => _isCounterSalesEnabled;
  bool get isHybridBillingEnabled => _isHybridBillingEnabled;
  bool get isB2BEnabled => _isB2BEnabled;
  bool get isPhoneEntryEnabled => _isPhoneEntryEnabled;
  bool get isShiftManagementEnabled => _isShiftManagementEnabled;
  bool get isSalesmanSelectionEnabled => _isSalesmanSelectionEnabled;

  SettingsService() {
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final prefs = await SharedPreferences.getInstance();
    _isShiftManagementEnabled = false;
    _isPhoneEntryEnabled = true;
    _isSalesmanSelectionEnabled = prefs.getBool(_keySalesmanSelection) ?? false;
    _isHybridBillingEnabled = prefs.getBool(_keyHybridBilling) ?? false;
    _isCounterSalesEnabled = prefs.getBool(_keyCounterSales) ?? false;
    notifyListeners();
  }

  Future<void> setCounterSales(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    _isCounterSalesEnabled = value;
    await prefs.setBool(_keyCounterSales, value);
    notifyListeners();
  }

  Future<void> setSalesmanSelection(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    _isSalesmanSelectionEnabled = value;
    await prefs.setBool(_keySalesmanSelection, value);
    notifyListeners();
  }

  Future<void> setB2B(bool value) async {
    _isB2BEnabled = value;
    notifyListeners();
  }

  Future<void> setPhoneEntry(bool value) async {
    _isPhoneEntryEnabled = value;
    notifyListeners();
  }

  Future<void> setShiftManagement(bool value) async {
    _isShiftManagementEnabled = value;
    notifyListeners();
  }

  Future<void> setHybridBilling(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    _isHybridBillingEnabled = value;
    await prefs.setBool(_keyHybridBilling, value);
    notifyListeners();
  }
}
