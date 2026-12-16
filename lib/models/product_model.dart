class Product {
  final String id;
  final String name;
  final String? description;
  final String? image;
  final String categoryId;
  final String? categoryName;
  final String? subCategoryId;
  final String? subCategoryName;
  final bool active;
  final List<ProductVariant> variants;
  final List<ProductAttribute> attributes;
  final double? averageRating;
  final int? totalReviews;
  final DateTime createdAt;

  Product({
    required this.id,
    required this.name,
    this.description,
    this.image,
    required this.categoryId,
    this.categoryName,
    this.subCategoryId,
    this.subCategoryName,
    required this.active,
    required this.variants,
    required this.attributes,
    this.averageRating,
    this.totalReviews,
    required this.createdAt,
  });

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      description: json['description'],
      image: json['image'],
      categoryId: json['categoryId'] ?? '',
      categoryName: json['categoryName'],
      subCategoryId: json['subCategoryId'],
      subCategoryName: json['subCategoryName'],
      active: json['active'] ?? true,
      variants: (json['variants'] as List<dynamic>?)
          ?.map((v) => ProductVariant.fromJson(v))
          .toList() ?? [],
      attributes: (json['attributes'] as List<dynamic>?)
          ?.map((a) => ProductAttribute.fromJson(a))
          .toList() ?? [],
      averageRating: json['averageRating']?.toDouble(),
      totalReviews: json['totalReviews'],
      createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'image': image,
      'categoryId': categoryId,
      'categoryName': categoryName,
      'subCategoryId': subCategoryId,
      'subCategoryName': subCategoryName,
      'active': active,
      'variants': variants.map((v) => v.toJson()).toList(),
      'attributes': attributes.map((a) => a.toJson()).toList(),
      'averageRating': averageRating,
      'totalReviews': totalReviews,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}

class ProductVariant {
  final String name;
  final double price;
  final double? originalPrice;
  final bool? isOnSale;

  ProductVariant({
    required this.name,
    required this.price,
    this.originalPrice,
    this.isOnSale,
  });

  factory ProductVariant.fromJson(Map<String, dynamic> json) {
    return ProductVariant(
      name: json['name'] ?? '',
      price: (json['price'] ?? 0).toDouble(),
      originalPrice: json['originalPrice']?.toDouble(),
      isOnSale: json['isOnSale'] ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'name': name,
      'price': price,
      'originalPrice': originalPrice,
      'isOnSale': isOnSale,
    };
  }
  
  bool get hasDiscount => isOnSale == true && originalPrice != null && originalPrice! > price;
  
  int get discountPercent {
    if (!hasDiscount) return 0;
    return ((originalPrice! - price) / originalPrice! * 100).round();
  }
}

class ProductAttribute {
  final String id;
  final String name;
  final String value;
  final String? icon;
  final int? displayOrder;

  ProductAttribute({
    required this.id,
    required this.name,
    required this.value,
    this.icon,
    this.displayOrder,
  });

  factory ProductAttribute.fromJson(Map<String, dynamic> json) {
    return ProductAttribute(
      id: json['id'] ?? '',
      name: json['name'] ?? '',
      value: json['value'] ?? '',
      icon: json['icon'],
      displayOrder: json['displayOrder'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'value': value,
      'icon': icon,
      'displayOrder': displayOrder,
    };
  }
}

