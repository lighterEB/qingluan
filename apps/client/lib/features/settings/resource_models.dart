class ResourceItem {
  const ResourceItem({
    required this.id,
    required this.kind,
    required this.name,
    required this.description,
    required this.source,
    required this.scope,
    required this.origin,
    required this.enabled,
    required this.path,
    this.loaded,
    this.removable = false,
    this.referencingAssistants = const [],
  });

  final String id;
  final String kind;
  final String name;
  final String description;
  final String source;
  final String scope;
  final String origin;
  final bool enabled;
  final String path;
  final bool? loaded;
  final bool removable;
  final List<String> referencingAssistants;

  factory ResourceItem.fromJson(Map<String, dynamic> json) {
    return ResourceItem(
      id: json['id'] as String? ?? '',
      kind: json['kind'] as String? ?? 'skill',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      source: json['source'] as String? ?? '',
      scope: json['scope'] as String? ?? 'user',
      origin: json['origin'] as String? ?? 'top-level',
      enabled: json['enabled'] as bool? ?? true,
      path: json['path'] as String? ?? '',
      loaded: json['loaded'] as bool?,
      removable: json['removable'] as bool? ?? false,
      referencingAssistants:
          (json['referencingAssistants'] as List<dynamic>? ?? const [])
              .cast<String>(),
    );
  }
}

class InstalledPackage {
  const InstalledPackage({
    required this.source,
    required this.scope,
    required this.filtered,
    required this.installedPath,
    this.version,
    this.referencingAssistants = const [],
  });

  final String source;
  final String scope;
  final bool filtered;
  final String? installedPath;
  final String? version;
  final List<String> referencingAssistants;

  factory InstalledPackage.fromJson(Map<String, dynamic> json) {
    return InstalledPackage(
      source: json['source'] as String? ?? '',
      scope: json['scope'] as String? ?? 'user',
      filtered: json['filtered'] as bool? ?? false,
      installedPath: json['installedPath'] as String?,
      version: json['version'] as String?,
      referencingAssistants:
          (json['referencingAssistants'] as List<dynamic>? ?? const [])
              .cast<String>(),
    );
  }
}

class ResourceDiagnostic {
  const ResourceDiagnostic({
    required this.type,
    required this.message,
    required this.path,
  });

  final String type;
  final String message;
  final String? path;

  factory ResourceDiagnostic.fromJson(Map<String, dynamic> json) {
    return ResourceDiagnostic(
      type: json['type'] as String? ?? 'error',
      message: json['message'] as String? ?? '',
      path: json['path'] as String?,
    );
  }
}

class ResourceCatalog {
  const ResourceCatalog({
    this.skills = const [],
    this.extensions = const [],
    this.packages = const [],
    this.diagnostics = const [],
  });

  final List<ResourceItem> skills;
  final List<ResourceItem> extensions;
  final List<InstalledPackage> packages;
  final List<ResourceDiagnostic> diagnostics;

  factory ResourceCatalog.fromJson(Map<String, dynamic> json) {
    return ResourceCatalog(
      skills: (json['skills'] as List<dynamic>? ?? const [])
          .map((item) => ResourceItem.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      extensions: (json['extensions'] as List<dynamic>? ?? const [])
          .map((item) => ResourceItem.fromJson(item as Map<String, dynamic>))
          .toList(growable: false),
      packages: (json['packages'] as List<dynamic>? ?? const [])
          .map(
            (item) => InstalledPackage.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
      diagnostics: (json['diagnostics'] as List<dynamic>? ?? const [])
          .map(
            (item) => ResourceDiagnostic.fromJson(item as Map<String, dynamic>),
          )
          .toList(growable: false),
    );
  }
}
