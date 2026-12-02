import 'store_model.dart';

class Order {
  final String id;
  final DateTime date;
  final String status;
  final String courierId;
  final String name;
  final String? courierName;
  final int totalQuantity;
  final int shippedQuantity;
  final int sisaQuantity; // ✅ TAMBAHAN
  final int returQuantity; // ✅ TAMBAHAN
  final double price;
  final double totalAmount;
  final int remaining;
  final String? note;
  final String paymentStatus;
  final String? paymentProof;
  final String? paymentMethod;
  final DateTime? paymentProofAt;
  final String? deliveryProof;
  final DateTime? deliveryProofAt;

  /// Foto bukti sisa (hanya ada di detail order).
  final String? sisaProof;
  final DateTime? sisaProofAt;

  /// Terisi setelah kurir melaporkan sisa → nota terkunci.
  final DateTime? sisaReportedAt;
  final Store? store;
  final List<OrderItem> items;

  const Order({
    required this.id,
    required this.date,
    required this.status,
    required this.courierId,
    required this.name,
    this.courierName,
    required this.totalQuantity,
    required this.shippedQuantity,
    this.sisaQuantity = 0, // ✅ TAMBAHAN
    this.returQuantity = 0, // ✅ TAMBAHAN
    required this.price,
    required this.totalAmount,
    required this.remaining,
    this.note,
    required this.paymentStatus,
    this.paymentProof,
    this.paymentMethod,
    this.paymentProofAt,
    this.deliveryProof,
    this.deliveryProofAt,
    this.sisaProof,
    this.sisaProofAt,
    this.sisaReportedAt,
    this.store,
    this.items = const [],
  });

  factory Order.fromJson(Map<String, dynamic> json) {
    return Order(
      id: _str(json['id']),
      date: _date(json['date']),
      status: _str(json['status'], 'DELIVERED'),
      courierId: _str(json['courierId']),
      name: _str(json['name']),
      courierName:
          json['courierName'] == null ? null : _str(json['courierName']),
      totalQuantity: _int(json['totalQuantity']),
      shippedQuantity: _int(json['shippedQuantity']),
      sisaQuantity: _int(json['sisaQuantity']), // ✅ TAMBAHAN
      returQuantity: _int(json['returQuantity']), // ✅ TAMBAHAN
      price: _double(json['price']),
      totalAmount: _double(json['totalAmount']),
      remaining: _int(json['remaining']),
      note: json['note'] == null ? null : _str(json['note']),
      paymentStatus: _str(json['paymentStatus'], 'UNPAID'),
      paymentProof:
          json['paymentProof'] == null ? null : _str(json['paymentProof']),
      paymentMethod:
          json['paymentMethod'] == null ? null : _str(json['paymentMethod']),
      paymentProofAt:
          json['paymentProofAt'] == null ? null : _date(json['paymentProofAt']),
      deliveryProof:
          json['deliveryProof'] == null ? null : _str(json['deliveryProof']),
      deliveryProofAt: json['deliveryProofAt'] == null
          ? null
          : _date(json['deliveryProofAt']),
      sisaProof: json['sisaProof'] == null ? null : _str(json['sisaProof']),
      sisaProofAt:
          json['sisaProofAt'] == null ? null : _date(json['sisaProofAt']),
      sisaReportedAt:
          json['sisaReportedAt'] == null ? null : _date(json['sisaReportedAt']),
      store: _parseStore(json['store']),
      items: _parseItems(json['items']),
    );
  }

  bool get isPaid => paymentStatus == 'PAID' || paymentStatus == 'VERIFIED';
  bool get isEditable => status != 'COMPLETED' && status != 'CANCELLED';
  bool get hasDeliveryProof =>
      deliveryProof != null && deliveryProof!.isNotEmpty;
  bool get hasPaymentProof => paymentProof != null && paymentProof!.isNotEmpty;

  /// Sudah terkirim: selesai, atau sudah ada bukti kirim. Daftar order dari
  /// API tidak memuat foto bukti (hanya waktunya), jadi cek keduanya.
  bool get isDelivered =>
      status == 'COMPLETED' || deliveryProofAt != null || hasDeliveryProof;

  /// Sisa sudah dilaporkan → nota tidak bisa diedit lagi.
  bool get isSisaReported => sisaReportedAt != null;
  bool get hasSisaProof => sisaProof != null && sisaProof!.isNotEmpty;

  // ============ HELPERS ============
  static String _str(dynamic v, [String fallback = '']) {
    if (v == null) return fallback;
    return v.toString();
  }

  static int _int(dynamic v, [int fallback = 0]) {
    if (v == null) return fallback;
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v.toString()) ?? fallback;
  }

  static double _double(dynamic v, [double fallback = 0]) {
    if (v == null) return fallback;
    if (v is double) return v;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString()) ?? fallback;
  }

  static DateTime _date(dynamic v) {
    if (v == null) return DateTime.now();
    if (v is DateTime) return v;
    return DateTime.tryParse(v.toString()) ?? DateTime.now();
  }

  static Store? _parseStore(dynamic v) {
    if (v == null) return null;
    if (v is Map) return Store.fromJson(Map<String, dynamic>.from(v));
    return null;
  }

  static List<OrderItem> _parseItems(dynamic v) {
    if (v == null || v is! List) return const [];
    return v
        .whereType<Map>()
        .map((e) => OrderItem.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

class OrderItem {
  final String id;
  final int quantity;
  final String? productId;
  final String? productName;

  const OrderItem({
    required this.id,
    required this.quantity,
    this.productId,
    this.productName,
  });

  factory OrderItem.fromJson(Map<String, dynamic> json) {
    Map<String, dynamic>? product;
    final p = json['product'];
    if (p is Map) product = Map<String, dynamic>.from(p);
    return OrderItem(
      id: json['id']?.toString() ?? '',
      quantity: _asInt(json['quantity']),
      productId: product?['id']?.toString(),
      productName: product?['name']?.toString(),
    );
  }

  static int _asInt(dynamic v) {
    if (v is int) return v;
    if (v is num) return v.toInt();
    return int.tryParse(v?.toString() ?? '') ?? 0;
  }
}
