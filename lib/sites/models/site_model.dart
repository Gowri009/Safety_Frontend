class SiteModel {
  final String siteId;
  final String name;
  final String description;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SiteModel({
    required this.siteId,
    required this.name,
    required this.description,
    this.createdAt,
    this.updatedAt,
  });

  factory SiteModel.fromJson(Map<String, dynamic> json) {
    return SiteModel(
      siteId: (json['site_id'] ?? json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? json['site_name'] ?? json['siteName'] ?? 'Unnamed Site').toString(),
      description: (json['description'] ?? '').toString(),
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'site_id': siteId,
    'name': name,
    'description': description,
    'created_at': createdAt?.toIso8601String(),
    'updated_at': updatedAt?.toIso8601String(),
  };

  SiteModel copyWith({
    String? siteId,
    String? name,
    String? description,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SiteModel(
      siteId: siteId ?? this.siteId,
      name: name ?? this.name,
      description: description ?? this.description,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

