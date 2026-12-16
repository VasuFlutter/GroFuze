class Coupon {
  final String code;
  final String type; // 'percentage' or 'fixed'
  final double value;
  final double? minOrderValue;
  final double? maxDiscount;
  final String? expiresAt;
  final String description;

  Coupon({
    required this.code,
    required this.type,
    required this.value,
    this.minOrderValue,
    this.maxDiscount,
    this.expiresAt,
    required this.description,
  });

  factory Coupon.fromJson(Map<String, dynamic> json) {
    return Coupon(
      code: json['code'] ?? '',
      type: json['type'] ?? 'fixed',
      value: (json['value'] ?? 0).toDouble(),
      minOrderValue: json['minOrderValue'] != null ? (json['minOrderValue'] as num).toDouble() : null,
      maxDiscount: json['maxDiscount'] != null ? (json['maxDiscount'] as num).toDouble() : null,
      expiresAt: json['expiresAt'],
      description: json['description'] ?? '',
    );
  }
}

