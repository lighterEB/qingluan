class WorkspaceItem {
  const WorkspaceItem({
    required this.id,
    required this.name,
    required this.path,
    required this.exists,
    required this.createdAt,
    required this.updatedAt,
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
      hasProtectedResources: json['hasProtectedResources'] as bool? ?? false,
      trustStatus: json['trustStatus'] as String? ?? 'undecided',
      needsTrustPrompt: json['needsTrustPrompt'] as bool? ?? false,
    );
  }
}
