import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'local_store.dart';
import 'medicine_catalog.dart';

@immutable
class DemoOrderLine {
  const DemoOrderLine({required this.medicineId, required this.quantity});

  final String medicineId;
  final int quantity;

  Map<String, dynamic> toJson() => {
    'medicine': medicineId,
    'quantity': quantity,
  };

  static DemoOrderLine? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final medicine = value['medicine'];
    final quantity = value['quantity'];
    if (medicine is! String || medicineById(medicine) == null) return null;
    if (quantity is! int || quantity < 1) return null;
    return DemoOrderLine(medicineId: medicine, quantity: quantity);
  }
}

@immutable
class DemoOrder {
  const DemoOrder({
    required this.id,
    required this.placedAt,
    required this.lines,
  });

  final String id;
  final DateTime placedAt;
  final List<DemoOrderLine> lines;

  int get itemCount => lines.fold(0, (total, line) => total + line.quantity);

  Map<String, dynamic> toJson() => {
    'id': id,
    'placedAt': placedAt.toIso8601String(),
    'lines': lines.map((line) => line.toJson()).toList(),
  };

  static DemoOrder? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    if (id is! String) return null;
    final rawLines = value['lines'];
    if (rawLines is! List) return null;
    final lines = rawLines
        .map(DemoOrderLine.fromJson)
        .whereType<DemoOrderLine>()
        .toList();
    if (lines.isEmpty) return null;
    return DemoOrder(
      id: id,
      placedAt:
          DateTime.tryParse(value['placedAt'] as String? ?? '') ??
          DateTime.now(),
      lines: lines,
    );
  }
}

/// Local-only demo cart and order history.
///
/// Nothing here is transmitted to a pharmacy; orders exist only on the device
/// and are labelled as demo records in the UI.
class PharmacyController extends ChangeNotifier {
  PharmacyController({required LocalStore store, DateTime Function()? clock})
    : _store = store,
      _clock = clock ?? DateTime.now;

  factory PharmacyController.preview({
    LocalStore? store,
    DateTime Function()? clock,
  }) {
    final controller = PharmacyController(
      store: store ?? MemoryStore(),
      clock: clock,
    );
    controller._isLoading = false;
    return controller;
  }

  static const cartKey = 'pharmacy_cart_v1';
  static const ordersKey = 'pharmacy_orders_v1';

  final LocalStore _store;
  final DateTime Function() _clock;
  final Map<String, int> _cart = {};
  final List<DemoOrder> _orders = [];

  bool _isLoading = true;
  int _orderSequence = 0;

  bool get isLoading => _isLoading;

  List<MedicineItem> get catalog => demoMedicineCatalog;

  Map<String, int> get cart => Map.unmodifiable(_cart);

  List<DemoOrder> get orders => List.unmodifiable(_orders);

  int get totalItems => _cart.values.fold(0, (total, value) => total + value);

  bool get cartEmpty => _cart.isEmpty;

  bool get hasOrders => _orders.isNotEmpty;

  int quantityOf(String medicineId) => _cart[medicineId] ?? 0;

  Future<void> initialize() async {
    final rawCart = _store.getString(cartKey);
    if (rawCart != null && rawCart.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCart);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final quantity = entry.value;
            if (quantity is int &&
                quantity > 0 &&
                medicineById(entry.key) != null) {
              _cart[entry.key] = quantity;
            }
          }
        }
      } catch (_) {
        _cart.clear();
      }
    }
    final rawOrders = _store.getString(ordersKey);
    if (rawOrders != null && rawOrders.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawOrders);
        if (decoded is List) {
          _orders
            ..clear()
            ..addAll(decoded.map(DemoOrder.fromJson).whereType<DemoOrder>());
        }
      } catch (_) {
        _orders.clear();
      }
    }
    _isLoading = false;
    notifyListeners();
  }

  Future<void> increment(String medicineId) async {
    if (medicineById(medicineId) == null) return;
    final next = quantityOf(medicineId) + 1;
    if (next > 20) return;
    _cart[medicineId] = next;
    notifyListeners();
    await _persistCart();
  }

  Future<void> decrement(String medicineId) async {
    final current = quantityOf(medicineId);
    if (current <= 0) return;
    if (current == 1) {
      _cart.remove(medicineId);
    } else {
      _cart[medicineId] = current - 1;
    }
    notifyListeners();
    await _persistCart();
  }

  Future<void> clearCart() async {
    _cart.clear();
    notifyListeners();
    try {
      await _store.remove(cartKey);
    } catch (_) {
      // The cart is already empty in memory; a failed erase is not fatal.
    }
  }

  /// Creates a demo order on this device and clears the cart.
  Future<DemoOrder?> placeOrder() async {
    if (_cart.isEmpty) return null;
    final lines = _cart.entries
        .map(
          (entry) =>
              DemoOrderLine(medicineId: entry.key, quantity: entry.value),
        )
        .toList();
    _orderSequence++;
    final order = DemoOrder(
      id: '${_clock().millisecondsSinceEpoch}-$_orderSequence',
      placedAt: _clock(),
      lines: lines,
    );
    _orders.insert(0, order);
    _cart.clear();
    notifyListeners();
    await _persistCart();
    await _persistOrders();
    return order;
  }

  Future<void> clearOrders() async {
    _orders.clear();
    notifyListeners();
    try {
      await _store.remove(ordersKey);
    } catch (_) {
      // History is already cleared in memory; a failed erase is not fatal.
    }
  }

  Future<void> _persistCart() async {
    try {
      if (_cart.isEmpty) {
        await _store.remove(cartKey);
        return;
      }
      await _store.setString(cartKey, jsonEncode(_cart));
    } catch (_) {
      // The cart stays visible in memory if the local write fails.
    }
  }

  Future<void> _persistOrders() async {
    try {
      await _store.setString(
        ordersKey,
        jsonEncode(_orders.map((order) => order.toJson()).toList()),
      );
    } catch (_) {
      // The order stays visible in memory if the local write fails.
    }
  }
}
