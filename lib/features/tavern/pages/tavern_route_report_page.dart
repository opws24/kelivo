import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/tavern/models/tavern_route_check.dart';
import '../../../core/tavern/tavern_settings.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../theme/app_font_weights.dart';
import '../../../theme/app_semantic_colors.dart';

/// Human-readable version of the anti-route check.
///
/// The raw request log keeps every byte for debugging; this page only keeps
/// the answer to "did the relay serve the model I asked for", plus what the
/// protection layer injected that turn.
class TavernRouteReportPage extends StatefulWidget {
  const TavernRouteReportPage({super.key});

  @override
  State<TavernRouteReportPage> createState() => _TavernRouteReportPageState();
}

class _TavernRouteReportPageState extends State<TavernRouteReportPage> {
  late final TavernSettings _settings;
  late List<TavernRouteCheck> _checks;

  @override
  void initState() {
    super.initState();
    _settings = context.read<TavernSettings>();
    _checks = _settings.routeChecks;
  }

  Future<void> _clear() async {
    final l10n = AppLocalizations.of(context)!;
    await _settings.clearRouteChecks();
    if (!mounted) return;
    setState(() => _checks = const <TavernRouteCheck>[]);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.tavernRouteClearDone)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.tavernRouteReport),
        actions: [
          IconButton(
            tooltip: l10n.tavernRouteClear,
            onPressed: _checks.isEmpty ? null : _clear,
            icon: const Icon(Lucide.Trash2),
          ),
        ],
      ),
      body: _checks.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Text(
                  l10n.tavernRouteEmpty,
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
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              itemCount: _checks.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (context, index) {
                return _CheckCard(check: _checks[index], l10n: l10n);
              },
            ),
    );
  }
}

class _CheckCard extends StatelessWidget {
  const _CheckCard({required this.check, required this.l10n});

  final TavernRouteCheck check;
  final AppLocalizations l10n;

  Color _verdictColor(BuildContext context) {
    final colors = context.appColors;
    return switch (check.verdict) {
      TavernRouteVerdict.match => colors.success,
      TavernRouteVerdict.mismatch => Theme.of(context).colorScheme.error,
      TavernRouteVerdict.unverified => colors.warning,
    };
  }

  String _verdictLabel() => switch (check.verdict) {
    TavernRouteVerdict.match => l10n.tavernRouteVerdictMatch,
    TavernRouteVerdict.mismatch => l10n.tavernRouteVerdictMismatch,
    TavernRouteVerdict.unverified => l10n.tavernRouteVerdictUnverified,
  };

  String _reasonLabel() => switch (check.note) {
    'verify_off' => l10n.tavernRouteReasonVerifyOff,
    'scope_out' => l10n.tavernRouteReasonScopeOut,
    'no_model' => l10n.tavernRouteReasonNoModel,
    _ => '',
  };

  String _timeLabel() {
    final t = check.time.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final muted = cs.onSurface.withValues(alpha: 0.55);
    final reason = _reasonLabel();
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
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _verdictColor(context),
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                _verdictLabel(),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: AppFontWeights.semibold,
                  color: _verdictColor(context),
                ),
              ),
              const Spacer(),
              Text(
                _timeLabel(),
                style: TextStyle(fontSize: 11.5, color: muted),
              ),
            ],
          ),
          if (check.conversationTitle.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              check.conversationTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
          const SizedBox(height: 8),
          _Line(label: l10n.tavernRouteExpected, value: check.expectedModel),
          const SizedBox(height: 3),
          _Line(label: l10n.tavernRouteServed, value: check.servedModel),
          if (reason.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(reason, style: TextStyle(fontSize: 11.5, color: muted)),
          ],
          if (check.applied.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              '${l10n.tavernRouteApplied}：${check.applied.join(' / ')}',
              style: TextStyle(fontSize: 11.5, height: 1.4, color: muted),
            ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 36,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              color: cs.onSurface.withValues(alpha: 0.45),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value.trim().isEmpty ? '—' : value,
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
      ],
    );
  }
}
