import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'theme.dart';

const qingluanSelectMenuHeight = 300.0;

class QingluanSelectOption<T> {
  const QingluanSelectOption({
    required this.value,
    required this.label,
    this.enabled = true,
  });

  final T value;
  final String label;
  final bool enabled;
}

/// 固定选项选择器。选中值由调用方持有，显示始终从当前选项派生。
/// 菜单使用官方 MenuAnchor 和 MenuItemButton；不维护另一份文本选中状态。
class QingluanSelect<T> extends StatefulWidget {
  const QingluanSelect({
    super.key,
    required this.value,
    this.label,
    required this.options,
    required this.onChanged,
    this.enabled = true,
    this.inline = false,
  });

  final bool inline;
  final T value;
  final String? label;
  final List<QingluanSelectOption<T>> options;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  State<QingluanSelect<T>> createState() => _QingluanSelectState<T>();
}

class _QingluanSelectState<T> extends State<QingluanSelect<T>> {
  final _triggerFocus = FocusNode();
  final _itemFocus = FocusNode();
  double? _menuWidth;
  bool _focused = false;
  bool _hovered = false;

  @override
  void dispose() {
    _triggerFocus.dispose();
    _itemFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = context.surfaces;
    final selected = widget.options
        .where((o) => o.value == widget.value)
        .firstOrNull;
    final initialItem = selected?.enabled == true
        ? selected
        : widget.options.where((o) => o.enabled).firstOrNull;
    final enabled = widget.enabled && initialItem != null;
    return MenuAnchor(
      childFocusNode: _triggerFocus,
      onClose: () {
        // A reopened menu starts at the current value, not the previous
        // directional traversal history of the now-removed overlay.
        final itemContext = _itemFocus.context;
        if (itemContext != null) {
          FocusTraversalGroup.of(itemContext)
              .invalidateScopeData(FocusScope.of(itemContext));
        }
      },
      crossAxisUnconstrained: false,
      style: MenuStyle(
        minimumSize: _menuWidth == null
            ? null
            : WidgetStatePropertyAll(Size(_menuWidth!, 0)),
        maximumSize: WidgetStatePropertyAll(
          Size(_menuWidth ?? double.infinity, qingluanSelectMenuHeight),
        ),
      ),
      menuChildren: [
        for (final option in widget.options)
          Semantics(
            selected: option.value == widget.value,
            child: MenuItemButton(
              focusNode: identical(option, initialItem) ? _itemFocus : null,
              onPressed: widget.enabled && option.enabled
                  ? () {
                      if (option.value != widget.value) {
                        widget.onChanged(option.value);
                      }
                    }
                  : null,
              requestFocusOnHover: false,
              style: option.value == widget.value
                  ? ButtonStyle(
                      backgroundColor: WidgetStatePropertyAll(
                        surfaces.selected,
                      ),
                    )
                  : null,
              trailingIcon: option.value == widget.value
                  ? const Icon(LucideIcons.check, size: 14)
                  : const SizedBox(width: 14),
              child: Text(
                option.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
      ],
      builder: (context, controller, child) => Semantics(
        expanded: controller.isOpen,
        child: TextButton(
          focusNode: _triggerFocus,
          onFocusChange: (value) => setState(() => _focused = value),
          onHover: (value) => setState(() => _hovered = value),
          onPressed: enabled
              ? () {
                  if (controller.isOpen) {
                    controller.close();
                  } else {
                    // Measure the laid-out trigger only when opening. Intrinsic
                    // dialog layout must not depend on LayoutBuilder.
                    setState(
                      () => _menuWidth = _triggerFocus.context!.size!.width,
                    );
                    controller.open();
                    // Focus traversal also scrolls the selected item into view.
                    // The overlay must be laid out before requesting visibility.
                    WidgetsBinding.instance.addPostFrameCallback((_) {
                      if (mounted &&
                          controller.isOpen &&
                          _itemFocus.context != null) {
                        FocusTraversalPolicy.defaultTraversalRequestFocusCallback(
                          _itemFocus,
                        );
                      }
                    });
                  }
                }
              : null,
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            overlayColor: Colors.transparent,
          ),
          child: InputDecorator(
            isFocused: _focused || controller.isOpen,
            isHovering: _hovered,
            isEmpty: selected == null,
            baseStyle: theme.dropdownMenuTheme.textStyle,
            decoration: InputDecoration(
              labelText: (widget.label?.isNotEmpty ?? false)
                  ? widget.label
                  : null,
              enabled: enabled,
              enabledBorder: widget.inline && !_hovered
                  ? InputBorder.none
                  : null,
              disabledBorder: widget.inline ? InputBorder.none : null,
              filled: widget.inline ? false : null,
              isDense: widget.inline ? true : null,
              constraints: widget.inline
                  ? const BoxConstraints(minHeight: 32)
                  : null,
              contentPadding: widget.inline
                  ? const EdgeInsets.symmetric(vertical: 6, horizontal: 8)
                  : null,
              suffixIconConstraints: widget.inline
                  ? const BoxConstraints(minWidth: 22, maxWidth: 22)
                  : null,
              suffixIcon: Icon(
                controller.isOpen
                    ? LucideIcons.chevronUp
                    : LucideIcons.chevronDown,
                size: widget.inline ? 13 : 16,
              ),
            ),
            child: Text(
              selected?.label ?? '',
              textAlign: widget.inline ? TextAlign.end : TextAlign.start,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.dropdownMenuTheme.textStyle?.copyWith(
                color: enabled ? surfaces.ink : surfaces.inkDisabled,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
