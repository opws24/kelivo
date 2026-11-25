import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/tavern/services/tavern_prompt_capture.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../theme/app_font_weights.dart';
import '../../../theme/app_semantic_colors.dart';

/// Shows the exact payload of a recent request after every pass has run.
///
/// The raw request log stays available for transport-level debugging; this
/// page answers "why did the model say that" by showing what it read.
class TavernPromptInspectorPage extends StatefulWidget {
  const TavernPromptInspectorPage({super.key});

  @override
  State<TavernPromptInspectorPage> createState() =>
      _TavernPromptInspectorPageState();
}

class _TavernPromptInspectorPageState extends State<TavernPromptInspectorPage> {
  var _selected = 0;
  String? _filterRole;
  final Set<String> _expanded = <String>{};

  void _copy(AppLocalizations l10n) {
    final snapshots = TavernPromptCapture.instance.snapshots;
    if (snapshots.isEmpty) return;
    final snapshot = snapshots[_selected.clamp(0, snapshots.length - 1)];
    Clipboard.setData(
      ClipboardData(text: TavernPromptCapture.instance.exportText(snapshot)),
    );
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.tavernPromptCopied)));
  }

  void _clear(AppLocalizations l10n) {
    TavernPromptCapture.instance.clear();
    setState(() {
      _selected = 0;
      _expanded.clear();
    });
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.tavernPromptCleared)));
  }

  Future<void> _pickSnapshot(
    AppLocalizations l10n,
    List<TavernPromptSnapshot> snapshots,
  ) async {
    final picked = await showModalBottomSheet<int>(
      context: context,
      showDragHandle: true,
      builder: (ctx) {
        return SafeArea(
          top: false,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: snapshots.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final snapshot = snapshots[index];
              final time = snapshot.time.toLocal();
              String two(int value) => value.toString().padLeft(2, '0');
              return ListTile(
                title: Text(snapshot.modelId),
                subtitle: Text(
                  '${two(time.month)}-${two(time.day)} '
                  '${two(time.hour)}:${two(time.minute)} · '
                  '${l10n.tavernPromptChars(snapshot.totalChars)}',
                ),
                trailing: index == _selected
                    ? const Icon(Lucide.Check, size: 18)
                    : null,
                onTap: () => Navigator.of(ctx).pop(index),
              );
            },
          ),
        );
      },
    );
    if (picked == null) return;
    setState(() => _selected = picked);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final snapshots = TavernPromptCapture.instance.snapshots;
    if (snapshots.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.tavernPromptInspector)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Text(
              l10n.tavernPromptEmpty,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: Theme.of(
                  context,
                ).colorScheme.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
        ),
      );
    }

    final snapshot = snapshots[_selected.clamp(0, snapshots.length - 1)];
    final visible = _filterRole == null
        ? snapshot.messages.indexed
        : snapshot.messages.indexed.where(
            (entry) => entry.$2.role == _filterRole,
          );

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tavernPromptInspector),
        actions: [
          if (snapshots.length > 1)
            IconButton(
              tooltip: l10n.tavernPromptHistory,
              onPressed: () => _pickSnapshot(l10n, snapshots),
              icon: const Icon(Lucide.History),
            ),
          IconButton(
            tooltip: l10n.tavernPromptCopyAll,
            onPressed: () => _copy(l10n),
            icon: const Icon(Lucide.Copy),
          ),
          IconButton(
            tooltip: l10n.tavernPromptClear,
            onPressed: () => _clear(l10n),
            icon: const Icon(Lucide.Trash2),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _MetaCard(snapshot: snapshot, l10n: l10n),
          const SizedBox(height: 10),
          Text(
            l10n.tavernPromptHint,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: 0.55),
            ),
          ),
          const SizedBox(height: 10),
          _FilterBar(
            selected: _filterRole,
            onChanged: (role) => setState(() => _filterRole = role),
            l10n: l10n,
          ),
          const SizedBox(height: 10),
          for (final entry in visible)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _MessageCard(
                index: entry.$1,
                message: entry.$2,
                expanded: _expanded.contains('${snapshot.time}#${entry.$1}'),
                onToggle: () {
                  final key = '${snapshot.time}#${entry.$1}';
                  setState(() {
                    if (!_expanded.remove(key)) _expanded.add(key);
                  });
                },
                onCopy: () {
                  Clipboard.setData(ClipboardData(text: entry.$2.text));
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(l10n.tavernPromptCopied)),
                  );
                },
                l10n: l10n,
              ),
            ),
        ],
      ),
    );
  }
}

class _MetaCard extends StatelessWidget {
  const _MetaCard({required this.snapshot, required this.l10n});

  final TavernPromptSnapshot snapshot;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.55);
    final time = snapshot.time.toLocal();
    String two(int value) => value.toString().padLeft(2, '0');
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: context.appColors.surfaceCardFill,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  snapshot.modelId,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: AppFontWeights.semibold,
                  ),
                ),
              ),
              Text(
                '${two(time.month)}-${two(time.day)} '
                '${two(time.hour)}:${two(time.minute)}',
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${snapshot.providerLabel} · max_tokens '
            '${snapshot.maxTokens ?? '-'} · '
            '${l10n.tavernPromptChars(snapshot.totalChars)}',
            style: TextStyle(fontSize: 11.5, color: muted),
          ),
          if (snapshot.applied.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${l10n.tavernPromptApplied}：${snapshot.applied.join(' / ')}',
              style: TextStyle(fontSize: 11.5, height: 1.4, color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _FilterBar extends StatelessWidget {
  const _FilterBar({
    required this.selected,
    required this.onChanged,
    required this.l10n,
  });

  final String? selected;
  final ValueChanged<String?> onChanged;
  final AppLocalizations l10n;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final options = <(String?, String)>[
      (null, l10n.tavernPromptFilterAll),
      ('system', l10n.tavernPromptRoleSystem),
      ('user', l10n.tavernPromptRoleUser),
      ('assistant', l10n.tavernPromptRoleAssistant),
      ('tool', l10n.tavernPromptRoleTool),
    ];
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final option in options)
          GestureDetector(
            onTap: () => onChanged(option.$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: option.$1 == selected
                    ? cs.primary.withValues(alpha: 0.16)
                    : cs.onSurface.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text(
                option.$2,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: option.$1 == selected
                      ? AppFontWeights.semibold
                      : null,
                  color: option.$1 == selected ? cs.primary : null,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({
    required this.index,
    required this.message,
    required this.expanded,
    required this.onToggle,
    required this.onCopy,
    required this.l10n,
  });

  final int index;
  final TavernPromptMessage message;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onCopy;
  final AppLocalizations l10n;

  String get _roleLabel => switch (message.role) {
    'system' => l10n.tavernPromptRoleSystem,
    'user' => l10n.tavernPromptRoleUser,
    'assistant' => l10n.tavernPromptRoleAssistant,
    'tool' => l10n.tavernPromptRoleTool,
    _ => message.role,
  };

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.55);
    final accent = switch (message.role) {
      'system' => cs.primary,
      'user' => context.appColors.success,
      'assistant' => cs.tertiary,
      _ => muted,
    };
    return Container(
      decoration: BoxDecoration(
        color: context.appColors.surfaceCardFill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: onToggle,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      _roleLabel,
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: AppFontWeights.semibold,
                        color: accent,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text('#$index', style: TextStyle(fontSize: 11, color: muted)),
                  const Spacer(),
                  Text(
                    l10n.tavernPromptChars(message.charCount),
                    style: TextStyle(fontSize: 11, color: muted),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    expanded ? Lucide.ChevronUp : Lucide.ChevronDown,
                    size: 16,
                    color: muted,
                  ),
                ],
              ),
            ),
          ),
          if (!expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Text(
                message.text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, height: 1.4, color: muted),
              ),
            ),
          if (expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SelectableText(
                    message.text,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.55,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 6),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: onCopy,
                      icon: const Icon(Lucide.Copy, size: 14),
                      label: Text(l10n.tavernPromptCopyAll),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
