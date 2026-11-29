class AssistantItem {
  const AssistantItem({
    required this.id,
    required this.name,
    required this.description,
    required this.icon,
    required this.systemPrompt,
    required this.modelProvider,
    required this.modelId,
    required this.thinkingLevel,
    required this.skillIds,
    required this.isBuiltin,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String name;
  final String description;
  final String icon;
  final String systemPrompt;
  final String? modelProvider;
  final String? modelId;
  final String? thinkingLevel;
  final List<String> skillIds;
  final bool isBuiltin;
  final String createdAt;
  final String updatedAt;

  factory AssistantItem.fromJson(Map<String, dynamic> json) {
    return AssistantItem(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      icon: json['icon'] as String? ?? 'bot',
      systemPrompt: json['systemPrompt'] as String? ?? '',
      modelProvider: json['modelProvider'] as String?,
      modelId: json['modelId'] as String?,
      thinkingLevel: json['thinkingLevel'] as String?,
      skillIds: (json['skillIds'] as List<dynamic>? ?? const [])
          .map((item) => item.toString())
          .toList(growable: false),
      isBuiltin: json['isBuiltin'] as bool? ?? false,
      createdAt: json['createdAt'] as String? ?? '',
      updatedAt: json['updatedAt'] as String? ?? '',
    );
  }
}

class SkillCandidate {
  const SkillCandidate({
    required this.id,
    required this.name,
    required this.description,
    required this.source,
    required this.scope,
    required this.available,
  });

  final String id;
  final String name;
  final String description;
  final String source;
  final String scope;
  final bool available;

  factory SkillCandidate.fromJson(Map<String, dynamic> json) {
    return SkillCandidate(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      description: json['description'] as String? ?? '',
      source: json['source'] as String? ?? '',
      scope: json['scope'] as String? ?? 'user',
      available: json['available'] as bool? ?? true,
    );
  }
}
