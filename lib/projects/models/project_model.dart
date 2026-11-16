class ProjectSiteItem {
  final String siteId;
  final String name;
  final String description; // e.g. "Main works area"
  final int usersCount; // e.g. 5

  const ProjectSiteItem({
    required this.siteId,
    required this.name,
    this.description = '',
    this.usersCount = 0,
  });

  factory ProjectSiteItem.fromJson(Map<String, dynamic> json) {
    return ProjectSiteItem(
      siteId: (json['site_id'] ?? json['id'] ?? '').toString(),
      name: (json['name'] ?? json['site_name'] ?? 'Unnamed Site').toString(),
      description: (json['description'] ?? json['zone'] ?? '').toString(),
      usersCount: json['users_count'] ?? json['usersCount'] ?? json['users']?.length ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'site_id': siteId,
    'name': name,
    'description': description,
    'users_count': usersCount,
  };
}

class ProjectModel {
  final String id;
  final String name;
  final String? code;
  final String? status;
  final String? location;
  final String? client;
  final String riskLevel; // 'High', 'Medium', 'Low'
  final String? description;
  final DateTime? startDate;
  final DateTime? endDate;
  final int sitesCount;
  final int usersCount;
  final List<ProjectSiteItem> sites;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isArchived => (status ?? '').trim().toUpperCase() == 'ARCHIVED';

  const ProjectModel({
    required this.id,
    required this.name,
    this.code,
    this.status = 'active',
    this.location,
    this.client,
    this.riskLevel = 'Medium',
    this.description,
    this.startDate,
    this.endDate,
    this.sitesCount = 0,
    this.usersCount = 0,
    this.sites = const [],
    this.createdAt,
    this.updatedAt,
  });

  factory ProjectModel.fromJson(Map<String, dynamic> json) {
    List<ProjectSiteItem> parsedSites = [];
    if (json['sites'] is List) {
      parsedSites = (json['sites'] as List)
          .whereType<Map>()
          .map((s) => ProjectSiteItem.fromJson(Map<String, dynamic>.from(s)))
          .toList();
    }

    final rawRisk = (json['risk_level'] ?? json['riskLevel'] ?? 'Medium').toString();
    final normalizedRisk = rawRisk.isNotEmpty
        ? rawRisk[0].toUpperCase() + rawRisk.substring(1).toLowerCase()
        : 'Medium';

    return ProjectModel(
      id: (json['project_id'] ?? json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['project_name'] ?? json['name'] ?? json['projectName'] ?? 'Untitled Project').toString(),
      code: (json['project_code'] ?? json['code'])?.toString(),
      status: (json['status'] ?? 'active').toString(),
      location: json['location']?.toString(),
      client: (json['client'] ?? json['clientName'])?.toString(),
      riskLevel: normalizedRisk,
      description: json['description']?.toString(),
      startDate: json['start_date'] != null ? DateTime.tryParse(json['start_date'].toString()) : null,
      endDate: json['end_date'] != null ? DateTime.tryParse(json['end_date'].toString()) : null,
      sitesCount: json['sitesCount'] ?? (parsedSites.isNotEmpty ? parsedSites.length : (json['sites_count'] ?? 0)),
      usersCount: json['usersCount'] ?? json['users_count'] ?? (json['users'] is List ? (json['users'] as List).length : 0),
      sites: parsedSites,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'project_id': id,
    'project_name': name,
    'project_code': code,
    'client': client,
    'risk_level': riskLevel.toLowerCase(),
    if (description != null && description!.isNotEmpty) 'description': description,
    if (status != null && status!.isNotEmpty) 'status': status,
    if (startDate != null) 'start_date': startDate!.toIso8601String().split('T')[0],
    if (endDate != null) 'end_date': endDate!.toIso8601String().split('T')[0],
    'sitesCount': sitesCount,
    'usersCount': usersCount,
    'sites': sites.map((s) => s.toJson()).toList(),
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
  };

  ProjectModel copyWith({
    String? id,
    String? name,
    String? code,
    String? status,
    String? location,
    String? client,
    String? riskLevel,
    String? description,
    DateTime? startDate,
    DateTime? endDate,
    int? sitesCount,
    int? usersCount,
    List<ProjectSiteItem>? sites,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return ProjectModel(
      id: id ?? this.id,
      name: name ?? this.name,
      code: code ?? this.code,
      status: status ?? this.status,
      location: location ?? this.location,
      client: client ?? this.client,
      riskLevel: riskLevel ?? this.riskLevel,
      description: description ?? this.description,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      sitesCount: sitesCount ?? this.sitesCount,
      usersCount: usersCount ?? this.usersCount,
      sites: sites ?? this.sites,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
