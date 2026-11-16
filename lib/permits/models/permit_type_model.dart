import 'package:flutter/material.dart';

class PermitTypeModel {
  final String id;
  final String title;
  final String subtitle;
  final String iconKey; // 'fire', 'height', 'electric', 'confined', 'general', 'excavation', 'lifting', 'chemical', 'warning'
  final String colorHex; // e.g. '#EF4444'
  final String riskLevel; // 'Medium', 'High', 'Very High'
  final bool isSystem;
  final bool isActive;

  const PermitTypeModel({
    required this.id,
    required this.title,
    required this.subtitle,
    this.iconKey = 'general',
    this.colorHex = '#3B82F6',
    this.riskLevel = 'High',
    this.isSystem = false,
    this.isActive = true,
  });

  IconData get iconData => Icons.verified_user_outlined;
  Color get color => const Color(0xFF2563EB);
  Color get lightBackgroundColor => const Color(0xFFEFF6FF);

  IconData get icon => iconData;
  Color get iconColor => color;
  Color get bgColor => lightBackgroundColor;

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'iconKey': iconKey,
        'colorHex': colorHex,
        'riskLevel': riskLevel,
        'isSystem': isSystem,
        'isActive': isActive,
      };

  factory PermitTypeModel.fromJson(Map<String, dynamic> json) => PermitTypeModel(
        id: (json['id'] ?? '').toString(),
        title: (json['title'] ?? '').toString(),
        subtitle: (json['subtitle'] ?? '').toString(),
        iconKey: (json['iconKey'] ?? json['icon_key'] ?? 'general').toString(),
        colorHex: (json['colorHex'] ?? json['color_hex'] ?? '#3B82F6').toString(),
        riskLevel: (json['riskLevel'] ?? json['risk_level'] ?? 'High').toString(),
        isSystem: json['isSystem'] == true || json['is_system'] == true,
        isActive: json['isActive'] != false && json['is_active'] != false,
      );

  PermitTypeModel copyWith({
    String? id,
    String? title,
    String? subtitle,
    String? iconKey,
    String? colorHex,
    String? riskLevel,
    bool? isSystem,
    bool? isActive,
  }) {
    return PermitTypeModel(
      id: id ?? this.id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      iconKey: iconKey ?? this.iconKey,
      colorHex: colorHex ?? this.colorHex,
      riskLevel: riskLevel ?? this.riskLevel,
      isSystem: isSystem ?? this.isSystem,
      isActive: isActive ?? this.isActive,
    );
  }
}
