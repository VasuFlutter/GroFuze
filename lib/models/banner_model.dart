class Banner {
  final String id;
  final String title;
  final String? description;
  final String image;
  final String? link;
  final int order;
  final bool active;
  final DateTime createdAt;

  Banner({
    required this.id,
    required this.title,
    this.description,
    required this.image,
    this.link,
    required this.order,
    required this.active,
    required this.createdAt,
  });

  factory Banner.fromJson(Map<String, dynamic> json) {
    return Banner(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      description: json['description'],
      image: json['image'] ?? '',
      link: json['link'],
      order: json['order'] ?? 0,
      active: json['active'] ?? true,
      createdAt: DateTime.parse(json['createdAt'] ?? DateTime.now().toIso8601String()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'image': image,
      'link': link,
      'order': order,
      'active': active,
      'createdAt': createdAt.toIso8601String(),
    };
  }
}

