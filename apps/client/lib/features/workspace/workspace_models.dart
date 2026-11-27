class WorkspaceItem {
  const WorkspaceItem({
    required this.id,
    required this.name,
    required this.path,
    required this.exists,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String path;
  final bool exists;
  final String createdAt;
  final String updatedAt;

  factory WorkspaceItem.fromJson(Map<String, dynamic> json) {
    return WorkspaceItem(
      id: json['id'] as String,
      name: json['name'] as String,
      path: json['path'] as String,
      exists: json['exists'] as bool? ?? true,
      createdAt: json['createdAt'] as String? ?? '',
      updatedAt: json['updatedAt'] as String? ?? '',
    );
  }
}
