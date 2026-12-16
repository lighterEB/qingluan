class WorkspaceItem {
  const WorkspaceItem({
    required this.id,
    required this.name,
    required this.path,
    required this.exists,
    required this.createdAt,
    required this.updatedAt,
    this.sourceType = 'local',
    this.gitUrl,
    this.gitBranch,
    this.gitParentPath,
    this.hasProtectedResources = false,
    this.trustStatus = 'undecided',
    this.needsTrustPrompt = false,
  });

  final String id;
  final String name;
  final String path;
  final bool exists;
  final String createdAt;
  final String updatedAt;
  final String sourceType;
  final String? gitUrl;
  final String? gitBranch;
  final String? gitParentPath;
  final bool hasProtectedResources;
  final String trustStatus;
  final bool needsTrustPrompt;

  factory WorkspaceItem.fromJson(Map<String, dynamic> json) {
    return WorkspaceItem(
      id: json['id'] as String,
      name: json['name'] as String,
      path: json['path'] as String,
      exists: json['exists'] as bool? ?? true,
      createdAt: json['createdAt'] as String? ?? '',
      updatedAt: json['updatedAt'] as String? ?? '',
      sourceType: json['sourceType'] as String? ?? 'local',
      gitUrl: json['gitUrl'] as String?,
      gitBranch: json['gitBranch'] as String?,
      gitParentPath: json['gitParentPath'] as String?,
      hasProtectedResources: json['hasProtectedResources'] as bool? ?? false,
      trustStatus: json['trustStatus'] as String? ?? 'undecided',
      needsTrustPrompt: json['needsTrustPrompt'] as bool? ?? false,
    );
  }
}
