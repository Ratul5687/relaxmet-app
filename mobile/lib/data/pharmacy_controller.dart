import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'local_store.dart';
import 'remote_content.dart';

@immutable
class PharmacyOrderLine {
  const PharmacyOrderLine({required this.medicineId, required this.quantity});

  final String medicineId;
  final int quantity;

  Map<String, dynamic> toJson() => {
    'medicine': medicineId,
    'quantity': quantity,
  };

  /// Orders are historical records, so a line stays valid even when the
  /// medicine is later unpublished. Only the id shape is enforced here.
  static PharmacyOrderLine? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final medicine = value['medicine'];
    final quantity = value['quantity'];
    if (medicine is! String || medicine.isEmpty || medicine.contains('/')) {
      return null;
    }
    if (quantity is! int || quantity < 1 || quantity > 20) return null;
    return PharmacyOrderLine(medicineId: medicine, quantity: quantity);
  }
}

@immutable
class PharmacyAddress {
  const PharmacyAddress({
    required this.name,
    required this.phone,
    required this.line,
  });

  final String name;
  final String phone;
  final String line;

  bool get isEmpty =>
      name.trim().isEmpty && phone.trim().isEmpty && line.trim().isEmpty;

  Map<String, dynamic> toJson() => {
    'name': name,
    'phone': phone,
    'line': line,
  };

  static PharmacyAddress? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final name = value['name'];
    final phone = value['phone'];
    final line = value['line'];
    if (name is! String || phone is! String || line is! String) return null;
    final address = PharmacyAddress(name: name, phone: phone, line: line);
    return address.isEmpty ? null : address;
  }
}

@immutable
class PharmacyOrder {
  const PharmacyOrder({
    required this.id,
    required this.placedAt,
    required this.lines,
    required this.subtotalCents,
    required this.deliveryFeeCents,
    required this.currency,
    this.address,
    this.status = 'saved',
  });

  final String id;
  final DateTime placedAt;
  final List<PharmacyOrderLine> lines;
  final int subtotalCents;

  /// Zero until a real delivery fee is configured by the pharmacy partner.
  final int deliveryFeeCents;
  final String currency;
  final PharmacyAddress? address;

  /// Only `saved` is ever written today: no pharmacy fulfilment or payment
  /// integration exists, so no later state is faked in the tracking screen.
  final String status;

  int get itemCount => lines.fold(0, (total, line) => total + line.quantity);

  int get totalCents => subtotalCents + deliveryFeeCents;

  String get total => formatMinorUnits(totalCents, currency);

  String get subtotal => formatMinorUnits(subtotalCents, currency);

  Map<String, dynamic> toJson() => {
    'id': id,
    'placedAt': placedAt.toIso8601String(),
    'subtotalCents': subtotalCents,
    'deliveryFeeCents': deliveryFeeCents,
    'currency': currency,
    'status': status,
    if (address != null) 'address': address!.toJson(),
    'lines': lines.map((line) => line.toJson()).toList(),
  };

  static PharmacyOrder? fromJson(Object? value) {
    if (value is! Map<String, dynamic>) return null;
    final id = value['id'];
    if (id is! String) return null;
    final rawLines = value['lines'];
    if (rawLines is! List) return null;
    final lines = rawLines
        .map(PharmacyOrderLine.fromJson)
        .whereType<PharmacyOrderLine>()
        .toList();
    if (lines.isEmpty) return null;
    final subtotal = value['subtotalCents'] is int
        ? value['subtotalCents'] as int
        : value['totalCents'] is int
        ? value['totalCents'] as int
        : 0;
    final fee = value['deliveryFeeCents'] is int
        ? value['deliveryFeeCents'] as int
        : 0;
    return PharmacyOrder(
      id: id,
      placedAt:
          DateTime.tryParse(value['placedAt'] as String? ?? '') ??
          DateTime.now(),
      lines: lines,
      subtotalCents: subtotal,
      deliveryFeeCents: fee,
      currency: value['currency'] is String
          ? value['currency'] as String
          : 'BDT',
      address: PharmacyAddress.fromJson(value['address']),
      status: value['status'] is String ? value['status'] as String : 'saved',
    );
  }
}

/// One resolvable cart row: the live medicine record plus the chosen quantity.
@immutable
class PharmacyCartLine {
  const PharmacyCartLine({required this.medicine, required this.quantity});

  final RemoteMedicine medicine;
  final int quantity;

  int get subtotalCents => medicine.priceCents * quantity;
}

/// Device-local cart and order history for the medicine catalogue.
///
/// The catalogue itself always comes from Firestore (Admin Panel). Prices shown
/// here are the published prices; nothing is deliverable from the app, so an
/// order is stored on the device only and labelled as such in the UI.
class PharmacyController extends ChangeNotifier {
  PharmacyController({required LocalStore store, DateTime Function()? clock})
    : _store = store,
      _clock = clock ?? DateTime.now;

  factory PharmacyController.preview({
    LocalStore? store,
    List<RemoteMedicine> medicines = const [],
    DateTime Function()? clock,
  }) {
    final controller = PharmacyController(
      store: store ?? MemoryStore(),
      clock: clock,
    );
    controller._medicines = List.unmodifiable(medicines);
    controller._isLoading = false;
    return controller;
  }

  static const cartKey = 'pharmacy_cart_v1';
  static const ordersKey = 'pharmacy_orders_v1';
  static const addressKey = 'pharmacy_address_v1';
  static const maxQuantityPerItem = 20;

  final LocalStore _store;
  final DateTime Function() _clock;
  final Map<String, int> _cart = {};
  final List<PharmacyOrder> _orders = [];

  List<RemoteMedicine> _medicines = const [];
  PharmacyAddress? _address;
  bool _isLoading = true;
  int _orderSequence = 0;

  bool get isLoading => _isLoading;

  PharmacyAddress? get address => _address;

  bool get hasAddress => _address != null;

  List<RemoteMedicine> get medicines => _medicines;

  bool get catalogueEmpty => _medicines.isEmpty;

  Map<String, int> get cart => Map.unmodifiable(_cart);

  List<PharmacyOrder> get orders => List.unmodifiable(_orders);

  int get totalItems => _cart.values.fold(0, (total, value) => total + value);

  bool get cartEmpty => _cart.isEmpty;

  bool get hasOrders => _orders.isNotEmpty;

  int quantityOf(String medicineId) => _cart[medicineId] ?? 0;

  RemoteMedicine? medicineById(String id) {
    for (final medicine in _medicines) {
      if (medicine.id == id) return medicine;
    }
    return null;
  }

  /// Cart rows resolved against the live catalogue, in catalogue order.
  List<PharmacyCartLine> get lines {
    final rows = <PharmacyCartLine>[];
    for (final medicine in _medicines) {
      final quantity = _cart[medicine.id] ?? 0;
      if (quantity > 0) {
        rows.add(PharmacyCartLine(medicine: medicine, quantity: quantity));
      }
    }
    return List.unmodifiable(rows);
  }

  int get subtotalCents =>
      lines.fold(0, (total, line) => total + line.subtotalCents);

  String get currency => _medicines.isEmpty ? 'BDT' : _medicines.first.currency;

  String get subtotal => formatMinorUnits(subtotalCents, currency);

  int get prescriptionItemCount =>
      lines.where((line) => line.medicine.prescriptionRequired).length;

  /// Replaces the catalogue with the latest Firestore snapshot. Cart rows whose
  /// medicine is no longer published are dropped so the cart can never carry an
  /// item the app is not allowed to show.
  void setMedicines(List<RemoteMedicine> medicines) {
    _medicines = List.unmodifiable(medicines);
    if (_medicines.isNotEmpty) {
      final available = {for (final medicine in _medicines) medicine.id};
      final before = _cart.length;
      _cart.removeWhere((id, _) => !available.contains(id));
      if (_cart.length != before) unawaited(_persistCart());
    }
    notifyListeners();
  }

  Future<void> initialize() async {
    final rawCart = _store.getString(cartKey);
    if (rawCart != null && rawCart.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawCart);
        if (decoded is Map<String, dynamic>) {
          for (final entry in decoded.entries) {
            final quantity = entry.value;
            final id = entry.key;
            if (id.isEmpty || id.contains('/')) continue;
            if (quantity is int &&
                quantity > 0 &&
                quantity <= maxQuantityPerItem) {
              _cart[id] = quantity;
            }
          }
        }
      } catch (_) {
        _cart.clear();
      }
    }
    final rawAddress = _store.getString(addressKey);
    if (rawAddress != null && rawAddress.isNotEmpty) {
      try {
        _address = PharmacyAddress.fromJson(jsonDecode(rawAddress));
      } catch (_) {
        _address = null;
      }
    }
    final rawOrders = _store.getString(ordersKey);
    if (rawOrders != null && rawOrders.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawOrders);
        if (decoded is List) {
          _orders
            ..clear()
            ..addAll(decoded.map(PharmacyOrder.fromJson).whereType<PharmacyOrder>());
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
    if (next > maxQuantityPerItem) return;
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

  Future<void> removeLine(String medicineId) async {
    if (_cart.remove(medicineId) == null) return;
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

  /// Saves a delivery address on this device (checkout pre-fill).
  Future<void> saveAddress(PharmacyAddress address) async {
    _address = address.isEmpty ? null : address;
    notifyListeners();
    try {
      if (_address == null) {
        await _store.remove(addressKey);
      } else {
        await _store.setString(addressKey, jsonEncode(_address!.toJson()));
      }
    } catch (_) {
      // The address stays usable in memory if the local write fails.
    }
  }

  /// Saves an order on this device and clears the cart. Nothing is sent to a
  /// pharmacy, which the checkout and tracking screens state explicitly.
  Future<PharmacyOrder?> placeOrder({PharmacyAddress? address}) async {
    if (_cart.isEmpty) return null;
    final rows = lines;
    if (rows.isEmpty) return null;
    if (address != null && !address.isEmpty) await saveAddress(address);
    final orderLines = [
      for (final row in rows)
        PharmacyOrderLine(
          medicineId: row.medicine.id,
          quantity: row.quantity,
        ),
    ];
    _orderSequence++;
    final now = _clock();
    final order = PharmacyOrder(
      id: 'RM${_stamp(now)}$_orderSequence',
      placedAt: now,
      lines: orderLines,
      subtotalCents: subtotalCents,
      deliveryFeeCents: 0,
      currency: currency,
      address: address ?? _address,
    );
    _orders.insert(0, order);
    _cart.clear();
    notifyListeners();
    await _persistCart();
    await _persistOrders();
    return order;
  }

  static String _stamp(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${two(value.year % 100)}${two(value.month)}${two(value.day)}'
        '${two(value.hour)}${two(value.minute)}';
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
