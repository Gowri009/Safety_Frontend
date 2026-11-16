import 'package:flutter/material.dart';

class UserModel {
  final String id;
  final String name;
  final String? username;
  final String? email;
  final String role;
  final String? roleId;
  final String? signinRoleName;
  final String? signinRoleId;
  final String company; // maps to employer in API
  final String? employeeCode;
  final bool isActive;
  final bool isInternal;
  final int projectsCount;
  final int sitesCount;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final Color? customAvatarColor;

  const UserModel({
    required this.id,
    required this.name,
    this.username,
    this.email,
    this.role = 'User',
    this.roleId,
    this.signinRoleName,
    this.signinRoleId,
    this.company = 'Internal',
    this.employeeCode,
    this.isActive = true,
    this.isInternal = true,
    this.projectsCount = 0,
    this.sitesCount = 0,
    this.createdAt,
    this.updatedAt,
    this.customAvatarColor,
  });

  bool get isSuperAdmin {
    final s = (signinRoleName ?? '').toLowerCase();
    final r = role.toLowerCase();
    return s.contains('superadmin') ||
        s.contains('super admin') ||
        r.contains('superadmin') ||
        r.contains('super admin');
  }

  bool get isJobUser {
    if (isSuperAdmin) return false;
    final n = name.trim().toLowerCase();
    final u = (username ?? '').trim().toLowerCase();

    // Exclude System Superadmin accounts
    if (n.contains('deepalakshmi') || u.contains('deepalakshmi')) {
      return false;
    }

    // All real employee users from employee_users table (even if role is temporarily pending/unassigned)
    return true;
  }

  String get employer => company;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'U';
    if (parts.length == 1) {
      return parts[0].substring(0, parts[0].length >= 2 ? 2 : 1).toUpperCase();
    }
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  Color get avatarColor {
    if (customAvatarColor != null) return customAvatarColor!;
    final lowerRole = role.toLowerCase();
    if (lowerRole.contains('superadmin')) {
      return const Color(0xFF6366F1); // Indigo
    } else if (lowerRole.contains('technician')) {
      return const Color(0xFFF59E0B); // Amber / Orange
    } else if (lowerRole.contains('engineer')) {
      return const Color(0xFF3B82F6); // Blue
    } else if (lowerRole.contains('supervisor')) {
      return const Color(0xFF10B981); // Emerald / Green
    } else if (lowerRole.contains('officer') || lowerRole.contains('wso')) {
      return const Color(0xFF8B5CF6); // Purple
    } else if (lowerRole.contains('manager') || lowerRole.contains('admin')) {
      return const Color(0xFFE11D48); // Rose
    }
    return const Color(0xFF0284C7);
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawName = json['name'] ?? json['fullName'];
    final username = json['username']?.toString();
    final name = (rawName != null && rawName.toString().trim().isNotEmpty)
        ? rawName.toString().trim()
        : (username != null && username.trim().isNotEmpty ? username.trim() : 'Unnamed User');

    final rawEmployer = json['employer'] ?? json['company'] ?? json['company_name'];
    final employer = (rawEmployer != null && rawEmployer.toString().trim().isNotEmpty)
        ? rawEmployer.toString().trim()
        : 'Internal';
    final isInternal = employer.toLowerCase() == 'internal' ||
        (json['is_internal'] == true || json['isInternal'] == true);

    final signinRoleName = (json['signin_role_name'] ?? json['signinRoleName'] ?? json['role_name'])?.toString();
    final signinRoleId = (json['signin_role_id'] ?? json['signinRoleId'])?.toString();

    final rawRole = json['role'] ?? json['designation'];
    final roleName = (rawRole != null && rawRole.toString().trim().isNotEmpty)
        ? rawRole.toString().trim()
        : 'Field Technician';

    return UserModel(
      id: (json['user_id'] ?? json['id'] ?? json['_id'] ?? '').toString(),
      name: name,
      username: username,
      email: json['email']?.toString(),
      role: roleName,
      roleId: json['role_id']?.toString(),
      signinRoleName: signinRoleName,
      signinRoleId: signinRoleId,
      company: employer,
      employeeCode: (json['employee_code'] ?? json['employeeCode'] ?? json['user_code'] ?? json['userCode'])?.toString(),
      isActive: json['is_active'] ?? json['isActive'] ?? true,
      isInternal: isInternal,
      projectsCount: json['projectsCount'] ?? json['projects_count'] ?? 0,
      sitesCount: json['sitesCount'] ?? json['sites_count'] ?? 0,
      createdAt: json['created_at'] != null ? DateTime.tryParse(json['created_at'].toString()) : null,
      updatedAt: json['updated_at'] != null ? DateTime.tryParse(json['updated_at'].toString()) : null,
    );
  }

  Map<String, dynamic> toJson() => {
    'user_id': id,
    'name': name,
    if (username != null) 'username': username,
    if (email != null) 'email': email,
    'employer': company,
    if (employeeCode != null) ...{
      'employee_code': employeeCode,
      'user_code': employeeCode,
    },
    'is_active': isActive,
    'role': role,
    if (roleId != null) 'role_id': roleId,
    if (signinRoleName != null) 'signin_role_name': signinRoleName,
    if (signinRoleId != null) 'signin_role_id': signinRoleId,
    'projects_count': projectsCount,
    'sites_count': sitesCount,
    if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
  };

  UserModel copyWith({
    String? id,
    String? name,
    String? username,
    String? email,
    String? role,
    String? roleId,
    String? signinRoleName,
    String? signinRoleId,
    String? company,
    String? employeeCode,
    bool? isActive,
    bool? isInternal,
    int? projectsCount,
    int? sitesCount,
    DateTime? createdAt,
    DateTime? updatedAt,
    Color? customAvatarColor,
  }) {
    return UserModel(
      id: id ?? this.id,
      name: name ?? this.name,
      username: username ?? this.username,
      email: email ?? this.email,
      role: role ?? this.role,
      roleId: roleId ?? this.roleId,
      signinRoleName: signinRoleName ?? this.signinRoleName,
      signinRoleId: signinRoleId ?? this.signinRoleId,
      company: company ?? this.company,
      employeeCode: employeeCode ?? this.employeeCode,
      isActive: isActive ?? this.isActive,
      isInternal: isInternal ?? this.isInternal,
      projectsCount: projectsCount ?? this.projectsCount,
      sitesCount: sitesCount ?? this.sitesCount,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      customAvatarColor: customAvatarColor ?? this.customAvatarColor,
    );
  }
}
