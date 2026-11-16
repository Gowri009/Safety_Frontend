class DashboardStatsModel {
  final int projectsCount;
  final int sitesCount;
  final int usersCount;
  final int subconsCount;

  const DashboardStatsModel({
    this.projectsCount = 0,
    this.sitesCount = 0,
    this.usersCount = 0,
    this.subconsCount = 0,
  });

  factory DashboardStatsModel.fromJson(Map<String, dynamic> json) {
    return DashboardStatsModel(
      projectsCount: json['projects_count'] ?? json['projectsCount'] ?? json['projects'] ?? 0,
      sitesCount: json['sites_count'] ?? json['sitesCount'] ?? json['sites'] ?? 0,
      usersCount: json['users_count'] ?? json['usersCount'] ?? json['users'] ?? 0,
      subconsCount: json['subcons_count'] ?? json['subconsCount'] ?? json['subcontractors'] ?? json['subcons'] ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
    'projects_count': projectsCount,
    'sites_count': sitesCount,
    'users_count': usersCount,
    'subcons_count': subconsCount,
  };
}
