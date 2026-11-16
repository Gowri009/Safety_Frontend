class SubcontractorModel {
  final String id;
  final String companyName;
  final String? uen;
  final String trade;
  final String bizSafeLevel; // 'Level 2', 'Level 3', 'Level 4', 'STAR'
  final String status; // 'Active', 'Suspended'
  final int usersCount;
  final DateTime? createdAt;

  const SubcontractorModel({
    required this.id,
    required this.companyName,
    this.uen,
    required this.trade,
    this.bizSafeLevel = 'Level 3',
    this.status = 'Active',
    this.usersCount = 0,
    this.createdAt,
  });

  factory SubcontractorModel.fromJson(Map<String, dynamic> json) {
    return SubcontractorModel(
      id: (json['subcon_id'] ?? json['id'] ?? json['subcontractor_id'] ?? json['_id'] ?? '').toString(),
      companyName: (json['company_name'] ?? json['companyName'] ?? json['name'] ?? 'Unnamed Subcontractor').toString(),
      uen: json['uen']?.toString(),
      trade: (json['trade'] ?? json['trade_type'] ?? 'General').toString(),
      bizSafeLevel: (json['bizsafe_level'] ?? json['bizSafeLevel'] ?? json['bizSafe'] ?? 'Level 3').toString(),
      status: (json['status'] ?? 'Active').toString(),
      usersCount: json['usersCount'] ?? json['users_count'] ?? json['users']?.length ?? 0,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'subcon_id': id,
    'company_name': companyName,
    'uen': uen,
    'trade': trade,
    'bizsafe_level': bizSafeLevel,
    'status': status,
    'users_count': usersCount,
    'created_at': createdAt?.toIso8601String(),
  };

  SubcontractorModel copyWith({
    String? id,
    String? companyName,
    String? uen,
    String? trade,
    String? bizSafeLevel,
    String? status,
    int? usersCount,
    DateTime? createdAt,
  }) {
    return SubcontractorModel(
      id: id ?? this.id,
      companyName: companyName ?? this.companyName,
      uen: uen ?? this.uen,
      trade: trade ?? this.trade,
      bizSafeLevel: bizSafeLevel ?? this.bizSafeLevel,
      status: status ?? this.status,
      usersCount: usersCount ?? this.usersCount,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
