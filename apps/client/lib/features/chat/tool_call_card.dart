import 'dart:convert';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../l10n/generated/app_localizations.dart';
import 'chat_models.dart';

class ToolCallAccordion extends StatefulWidget {
  const ToolCallAccordion({super.key, required this.call});

  final ToolCallItem call;

  @override
  State<ToolCallAccordion> createState() => _ToolCallAccordionState();
}

class _ToolCallAccordionState extends State<ToolCallAccordion> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final surfaces = context.surfaces;
    final scheme = Theme.of(context).colorScheme;
    final call = widget.call;
    final (statusColor, statusLabel) = switch (call.status) {
      'pending_approval' => (scheme.tertiary, l10n.statusWaitingApproval),
      'denied' => (scheme.tertiary, l10n.toolStatusDenied),
      'cancelled' => (surfaces.inkMuted, l10n.toolStatusCancelled),
      'failed' => (scheme.error, l10n.toolStatusFailed),
      'completed' => (surfaces.success, l10n.toolStatusCompleted),
      _ => (scheme.primary, l10n.toolStatusRunning),
    };
    final outputColor = call.isError && call.status == 'failed'
        ? scheme.error
        : (call.status == 'denied' || call.status == 'cancelled'
              ? surfaces.inkSecondary
              : surfaces.ink);

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Material(
        color: surfaces.subtle,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(QingluanRadius.md),
          side: BorderSide(color: surfaces.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              borderRadius: BorderRadius.circular(QingluanRadius.md),
              hoverColor: surfaces.hover,
              splashColor: surfaces.pressed,
              highlightColor: surfaces.pressed,
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 7,
                ),
                child: Row(
                  children: [
                    Icon(
                      _expanded
                          ? LucideIcons.chevronDown
                          : LucideIcons.chevronRight,
                      size: 16,
                      color: surfaces.inkMuted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      call.name,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: surfaces.ink,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      statusLabel,
                      style: TextStyle(fontSize: 11, color: statusColor),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        call.input['path']?.toString() ??
                            call.input['command']?.toString() ??
                            '',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          color: surfaces.inkMuted,
                          fontFamily: QingluanFonts.mono,
                          fontFamilyFallback: QingluanFonts.monoFallback,
                        ),
                      ),
                    ),
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: statusColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded)
              Container(
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SelectableText(
                      const JsonEncoder.withIndent('  ').convert(call.input),
                      style: TextStyle(
                        fontSize: 11.5,
                        fontFamily: QingluanFonts.mono,
                        fontFamilyFallback: QingluanFonts.monoFallback,
                        color: surfaces.inkSecondary,
                      ),
                    ),
                    if (call.output != null && call.output!.isNotEmpty) ...[
                      const Divider(height: 12),
                      SelectableText(
                        call.output!,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontFamily: QingluanFonts.mono,
                          fontFamilyFallback: QingluanFonts.monoFallback,
                          color: outputColor,
                        ),
                      ),
                      if (call.truncated)
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            l10n.toolOutputTruncated,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: surfaces.inkMuted,
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
