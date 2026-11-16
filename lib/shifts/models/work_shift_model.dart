class WorkShiftModel {
  final String id;
  final String name;
  final String startTime;
  final String endTime;
  final String type; // 'Morning' | 'Afternoon' | 'Night' | 'Day'
  final String? description;
  final bool isActive;

  const WorkShiftModel({
    required this.id,
    required this.name,
    required this.startTime,
    required this.endTime,
    this.type = 'Morning',
    this.description,
    this.isActive = true,
  });

  String get timingFormatted => '$startTime – $endTime';

  factory WorkShiftModel.fromJson(Map<String, dynamic> json) {
    return WorkShiftModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? json['shift_name'] ?? 'Shift').toString(),
      startTime: (json['start_time'] ?? json['startTime'] ?? '08:00').toString(),
      endTime: (json['end_time'] ?? json['endTime'] ?? '17:00').toString(),
      type: (json['type'] ?? 'Morning').toString(),
      description: json['description']?.toString(),
      isActive: json['is_active'] ?? json['isActive'] ?? true,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'start_time': startTime,
    'end_time': endTime,
    'type': type,
    'description': description,
    'is_active': isActive,
  };

  WorkShiftModel copyWith({
    String? id,
    String? name,
    String? startTime,
    String? endTime,
    String? type,
    String? description,
    bool? isActive,
  }) {
    return WorkShiftModel(
      id: id ?? this.id,
      name: name ?? this.name,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      type: type ?? this.type,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
    );
  }
}

