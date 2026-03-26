import 'package:flutter/material.dart';

enum SaleMode {
  counter,
}

extension SaleModeExtension on SaleMode {
  String get displayName {
    switch (this) {
      case SaleMode.counter:
        return 'Counter Sale';
      default:
        return '';
    }
  }

  // Returns the API endpoint string for this mode
  String get apiEndpoint {
    switch (this) {
      case SaleMode.counter:
        return 'counter';
      default:
        return '';
    }
  }

  IconData get icon {
    switch (this) {
      case SaleMode.counter:
        return Icons.storefront_outlined;
      default:
        return Icons.error;
    }
  }
}
