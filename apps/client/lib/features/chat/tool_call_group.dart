import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';
import 'tool_call_card.dart';

class ToolCalls extends StatelessWidget {
  const ToolCalls({super.key, required this.calls});

  final List<ToolCallItem> calls;

  @override
  Widget build(BuildContext context) {
    final groups = <Widget>[];
    var index = 0;
    while (index < calls.length) {
      final first = calls[index++];
      if (!_completed(first)) {
        groups.add(ToolCallAccordion(key: ValueKey(first.id), call: first));
        continue;
      }
      final start = index - 1;
      while (index < calls.length && _completed(calls[index])) {
        index++;
      }
      if (index - start == 1) {
        groups.add(ToolCallAccordion(key: ValueKey(first.id), call: first));
      } else {
        groups.add(
          _CompletedToolGroup(
            key: ValueKey((first.id, 'completed')),
            calls: calls.sublist(start, index),
          ),
        );
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: groups,
    );
  }

  bool _completed(ToolCallItem call) =>
      call.status == 'completed' && !call.isError;
}

class _CompletedToolGroup extends StatelessWidget {
  const _CompletedToolGroup({super.key, required this.calls});

  final List<ToolCallItem> calls;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(QingluanRadius.md),
      side: BorderSide(color: surfaces.border),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: ExpansionTile(
        dense: true,
        backgroundColor: surfaces.subtle,
        collapsedBackgroundColor: surfaces.subtle,
        shape: shape,
        collapsedShape: shape,
        childrenPadding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
        leading: Icon(
          LucideIcons.circleCheck,
          size: 16,
          color: surfaces.success,
        ),
        title: Text(l10n.completedToolCalls(calls.length)),
        children: [
          for (final call in calls)
            ToolCallAccordion(key: ValueKey(call.id), call: call),
        ],
      ),
    );
  }
}
