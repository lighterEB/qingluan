class GitChangeEntry {
  const GitChangeEntry({
    required this.path,
    required this.badge,
    required this.staged,
    required this.untracked,
  });

  final String path;
  final String badge;
  final bool staged;
  final bool untracked;
}

class GitChangedFileItem {
  const GitChangedFileItem({
    required this.path,
    required this.indexStatus,
    required this.workTreeStatus,
    required this.untracked,
    required this.staged,
  });

  final String path;
  final String indexStatus;
  final String workTreeStatus;
  final bool untracked;
  final bool staged;

  bool get hasStagedChange =>
      !untracked &&
      (staged || (indexStatus.trim().isNotEmpty && indexStatus != '?'));

  bool get hasUnstagedChange =>
      untracked || (workTreeStatus.trim().isNotEmpty && workTreeStatus != ' ');

  String get stagedBadge =>
      indexStatus.trim().isNotEmpty && indexStatus != '?' ? indexStatus : 'M';

  String get unstagedBadge => untracked
      ? 'U'
      : (workTreeStatus.trim().isNotEmpty ? workTreeStatus : 'M');

  String get badge =>
      untracked ? 'U' : (workTreeStatus != ' ' ? workTreeStatus : indexStatus);

  List<GitChangeEntry> expandEntries() {
    if (hasStagedChange && hasUnstagedChange) {
      return [
        GitChangeEntry(
          path: path,
          badge: stagedBadge,
          staged: true,
          untracked: false,
        ),
        GitChangeEntry(
          path: path,
          badge: unstagedBadge,
          staged: false,
          untracked: false,
        ),
      ];
    }
    if (hasStagedChange) {
      return [
        GitChangeEntry(
          path: path,
          badge: stagedBadge,
          staged: true,
          untracked: false,
        ),
      ];
    }
    return [
      GitChangeEntry(
        path: path,
        badge: unstagedBadge,
        staged: false,
        untracked: untracked,
      ),
    ];
  }

  factory GitChangedFileItem.fromJson(Map<String, dynamic> json) {
    return GitChangedFileItem(
      path: json['path'] as String,
      indexStatus: json['indexStatus'] as String? ?? ' ',
      workTreeStatus: json['workTreeStatus'] as String? ?? ' ',
      untracked: json['untracked'] as bool? ?? false,
      staged: json['staged'] as bool? ?? false,
    );
  }
}

class GitStatusData {
  const GitStatusData({
    required this.isGitRepo,
    this.branch,
    this.turnChanges = const [],
    this.workspaceChanges = const [],
  });

  final bool isGitRepo;
  final String? branch;
  final List<GitChangedFileItem> turnChanges;
  final List<GitChangedFileItem> workspaceChanges;

  int get totalChangedFileCount => {
    for (final item in turnChanges) item.path,
    for (final item in workspaceChanges) item.path,
  }.length;

  bool containsDiffTarget(String path, bool staged) {
    for (final item in [...turnChanges, ...workspaceChanges]) {
      if (item.path != path) continue;
      if (item.expandEntries().any((entry) => entry.staged == staged)) {
        return true;
      }
    }
    return false;
  }

  factory GitStatusData.fromJson(Map<String, dynamic> json) {
    return GitStatusData(
      isGitRepo: json['isGitRepo'] as bool? ?? false,
      branch: json['branch'] as String?,
      turnChanges: (json['turnChanges'] as List<dynamic>? ?? const [])
          .map((e) => GitChangedFileItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
      workspaceChanges: (json['workspaceChanges'] as List<dynamic>? ?? const [])
          .map((e) => GitChangedFileItem.fromJson(e as Map<String, dynamic>))
          .toList(growable: false),
    );
  }
}

class GitDiffData {
  const GitDiffData({
    required this.path,
    required this.diff,
    required this.additions,
    required this.deletions,
    required this.truncated,
    this.staged = false,
  });

  final String path;
  final String diff;
  final int additions;
  final int deletions;
  final bool truncated;
  final bool staged;

  factory GitDiffData.fromJson(
    Map<String, dynamic> json, {
    bool staged = false,
  }) {
    return GitDiffData(
      path: json['path'] as String? ?? '',
      diff: json['diff'] as String? ?? '',
      additions: json['additions'] as int? ?? 0,
      deletions: json['deletions'] as int? ?? 0,
      truncated: json['truncated'] as bool? ?? false,
      staged: json['staged'] as bool? ?? staged,
    );
  }
}

class WorkspaceFileItem {
  const WorkspaceFileItem({
    required this.path,
    required this.name,
    required this.isDirectory,
    this.size,
  });

  final String path;
  final String name;
  final bool isDirectory;
  final int? size;

  factory WorkspaceFileItem.fromJson(Map<String, dynamic> json) {
    return WorkspaceFileItem(
      path: json['path'] as String,
      name: json['name'] as String,
      isDirectory: json['isDirectory'] as bool? ?? false,
      size: json['size'] as int?,
    );
  }
}

class FilePreviewData {
  const FilePreviewData({
    required this.path,
    required this.size,
    required this.isBinary,
    required this.truncated,
    this.content,
  });

  final String path;
  final int size;
  final bool isBinary;
  final bool truncated;
  final String? content;

  factory FilePreviewData.fromJson(Map<String, dynamic> json) {
    return FilePreviewData(
      path: json['path'] as String? ?? '',
      size: json['size'] as int? ?? 0,
      isBinary: json['isBinary'] as bool? ?? false,
      truncated: json['truncated'] as bool? ?? false,
      content: json['content'] as String?,
    );
  }
}

class SessionContextFileItem {
  const SessionContextFileItem({
    required this.path,
    required this.name,
    required this.kind,
    required this.scope,
    required this.size,
  });

  final String path;
  final String name;
  final String kind;
  final String scope;
  final int size;

  factory SessionContextFileItem.fromJson(Map<String, dynamic> json) {
    final path = json['path'] as String? ?? '';
    final fallbackName = path.split('/').last;
    return SessionContextFileItem(
      path: path,
      name:
          json['name'] as String? ??
          (fallbackName.isEmpty ? path : fallbackName),
      kind: json['kind'] as String? ?? 'context',
      scope: json['scope'] as String? ?? 'workspace',
      size: json['size'] as int? ?? 0,
    );
  }
}

class ContextFilePreviewData {
  const ContextFilePreviewData({
    required this.path,
    required this.name,
    required this.kind,
    required this.scope,
    required this.content,
    required this.size,
    required this.truncated,
  });

  final String path;
  final String name;
  final String kind;
  final String scope;
  final String content;
  final int size;
  final bool truncated;

  factory ContextFilePreviewData.fromJson(Map<String, dynamic> json) {
    return ContextFilePreviewData(
      path: json['path'] as String? ?? '',
      name: json['name'] as String? ?? '',
      kind: json['kind'] as String? ?? 'context',
      scope: json['scope'] as String? ?? 'workspace',
      content: json['content'] as String? ?? '',
      size: json['size'] as int? ?? 0,
      truncated: json['truncated'] as bool? ?? false,
    );
  }
}

class ContextPart {
  const ContextPart({
    required this.source,
    required this.label,
    required this.tokens,
    this.messageId,
    this.toolCallId,
  });
  final int source, tokens;
  final String label;
  final String? messageId, toolCallId;
}

class SessionContextBreakdownItem {
  const SessionContextBreakdownItem({
    required this.id,
    required this.group,
    this.details = const [],
    this.count = 0,
    required this.tokens,
  });

  final String id;
  final String group;
  final int tokens, count;
  final List<ContextPart> details;
  bool get canOpen => details.isNotEmpty || id == 'unclassified';

  factory SessionContextBreakdownItem.fromJson(Map<String, dynamic> json) =>
      SessionContextBreakdownItem(
        id: json['id'] as String? ?? '',
        group: json['group'] as String? ?? 'session',
        count: json['count'] as int? ?? 0,
        details: [
          for (final p
              in (json['details'] as List? ?? const [])
                  .cast<Map<String, dynamic>>())
            ContextPart(
              messageId: p['messageId'] as String?,
              toolCallId: p['toolCallId'] as String?,
              source: p['source'] as int,
              label: p['label'] as String,
              tokens: p['tokens'] as int,
            ),
        ],
        tokens: json['tokens'] as int? ?? 0,
      );
}

class SessionContextTimelinePoint {
  const SessionContextTimelinePoint({
    required this.tokens,
    required this.cumulative,
    required this.category,
    this.categories = const {},
    this.input = 0,
    required this.index,
    required this.cache,
    this.reset = false,
  });

  final int? tokens;
  final int index, cache, input;
  final Set<String> categories;
  final bool reset;
  final int cumulative;
  final String category;

  factory SessionContextTimelinePoint.fromJson(Map<String, dynamic> json) =>
      SessionContextTimelinePoint(
        tokens: json['tokens'] as int?,
        index: json['index'] as int,
        input: json['input'] as int? ?? 0,
        categories: (json['categories'] as List? ?? const [])
            .cast<String>()
            .toSet(),
        cache: json['cache'] as int,
        reset: json['reset'] == true,
        cumulative: json['cumulative'] as int? ?? 0,
        category: json['category'] as String? ?? '',
      );
}

class SessionContextBreakdown {
  const SessionContextBreakdown({
    required this.total,
    required this.items,
    required this.timeline,
    this.accuracy = 'estimate',
    this.compactAt,
    this.estimated,
  });
  final String accuracy;
  final int? compactAt, estimated;

  final int total;
  final List<SessionContextBreakdownItem> items;
  final List<SessionContextTimelinePoint> timeline;

  factory SessionContextBreakdown.fromJson(Map<String, dynamic> json) {
    final items = (json['items'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              SessionContextBreakdownItem.fromJson(e as Map<String, dynamic>),
        )
        .toList(growable: false);
    final timeline = (json['timeline'] as List<dynamic>? ?? const [])
        .map(
          (e) =>
              SessionContextTimelinePoint.fromJson(e as Map<String, dynamic>),
        )
        .toList(growable: false);
    return SessionContextBreakdown(
      total: json['total'] as int? ?? 0,
      items: items,
      timeline: timeline,
      accuracy: json['accuracy'] as String? ?? 'estimate',
      compactAt: json['compactAt'] as int?,
      estimated: json['estimated'] as int?,
    );
  }
}

class SessionContextData {
  const SessionContextData({
    required this.sessionId,
    this.tokens,
    this.contextWindow,
    this.percent,
    this.contextBreakdown,
    required this.userMessages,
    required this.assistantMessages,
    required this.totalTokens,
    required this.inputTokens,
    required this.outputTokens,
    required this.cost,
    this.cacheReadTokens = 0,
    this.cacheWriteTokens = 0,
    this.availableTools = const [],
    this.contextFiles = const [],
  });

  final String sessionId;
  final int? tokens;
  final int? contextWindow;
  final double? percent;
  final SessionContextBreakdown? contextBreakdown;
  final int userMessages;
  final int assistantMessages;
  final int totalTokens;
  final int inputTokens;
  final int outputTokens;
  final double? cost;
  final int cacheReadTokens;
  final int cacheWriteTokens;
  final List<({String name, String description})> availableTools;
  final List<SessionContextFileItem> contextFiles;

  factory SessionContextData.fromJson(Map<String, dynamic> json) {
    final usage = json['contextUsage'] as Map<String, dynamic>?;
    final stats = json['stats'] as Map<String, dynamic>? ?? const {};
    final tools = (json['availableTools'] as List<dynamic>? ?? const [])
        .map((e) {
          final m = e as Map<String, dynamic>;
          return (
            name: m['name'] as String? ?? '',
            description: m['description'] as String? ?? '',
          );
        })
        .toList(growable: false);
    final files = (json['contextFiles'] as List<dynamic>? ?? const [])
        .map((e) => SessionContextFileItem.fromJson(e as Map<String, dynamic>))
        .toList(growable: false);
    return SessionContextData(
      sessionId: json['sessionId'] as String? ?? '',
      tokens: usage?['tokens'] as int?,
      contextWindow: usage?['contextWindow'] as int?,
      percent: (usage?['percent'] as num?)?.toDouble(),
      contextBreakdown: json['contextBreakdown'] is Map<String, dynamic>
          ? SessionContextBreakdown.fromJson(
              json['contextBreakdown'] as Map<String, dynamic>,
            )
          : null,
      userMessages: stats['userMessages'] as int? ?? 0,
      assistantMessages: stats['assistantMessages'] as int? ?? 0,
      totalTokens: stats['totalTokens'] as int? ?? 0,
      inputTokens: stats['inputTokens'] as int? ?? 0,
      outputTokens: stats['outputTokens'] as int? ?? 0,
      cost: (stats['cost'] as num?)?.toDouble(),
      cacheReadTokens: stats['cacheReadTokens'] as int? ?? 0,
      cacheWriteTokens: stats['cacheWriteTokens'] as int? ?? 0,
      availableTools: tools,
      contextFiles: files,
    );
  }
}
