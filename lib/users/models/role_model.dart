class RoleModel {
  final String roleId;
  final String roleName;
  final String? description;
  final int totalUsers;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const RoleModel({
    required this.roleId,
    required this.roleName,
    this.description,
    this.totalUsers = 0,
    this.createdAt,
    this.updatedAt,
  });

  factory RoleModel.fromJson(Map<String, dynamic> json) {
    return RoleModel(
      roleId: (json['role_id'] ?? json['id'] ?? '').toString(),
      roleName: (json['role_name'] ?? json['name'] ?? json['roleName'] ?? '').toString(),
      description: json['description']?.toString(),
      totalUsers: json['total_users'] is int
          ? json['total_users'] as int
          : int.tryParse(json['total_users']?.toString() ?? '0') ?? 0,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'role_id': roleId,
    'role_name': roleName,
    if (description != null) 'description': description,
    'total_users': totalUsers,
  };
}

