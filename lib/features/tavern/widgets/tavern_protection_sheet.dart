import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/models/preset/chat_preset.dart';
import '../../../core/models/preset/tavern_protection.dart';
import '../../../core/providers/assistant_provider.dart';
import '../../../core/providers/preset_provider.dart';
import '../../../core/providers/settings_provider.dart';
import '../../../core/services/chat/chat_service.dart';
import '../../../core/services/haptics.dart';
import '../../../core/services/preset/preset_binding_resolver.dart';
import '../../../core/services/preset/tavern_protection_profile.dart';
import '../../../core/services/preset/tavern_protection_resolver.dart';
import '../../../core/tavern/models/tavern_route_check.dart';
import '../../../core/tavern/tavern_settings.dart';
import '../../../icons/lucide_adapter.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/form_sheet.dart';
import '../../../shared/widgets/ios_form_text_field.dart';
import '../../../shared/widgets/ios_switch.dart';
import '../../../shared/widgets/ios_tactile.dart';
import '../../../theme/app_font_weights.dart';

/// Which layer the sheet edits.
enum TavernProtectionEditTarget {
  /// Per-conversation override (`extras['tavern.protection']`).
  conversation,

  /// User-level default (设置 → 酒馆前端), used by every chat.
  global,
}

Future<void> showTavernProtectionSheet(
  BuildContext context, {
  required TavernProtectionEditTarget target,
}) {
  return showFormSheet<void>(
    context,
    builder: (_) => TavernProtectionSheet(target: target),
  );
}

/// AR6-style control surface for the send-time protection layer.
class TavernProtectionSheet extends StatefulWidget {
  const TavernProtectionSheet({super.key, required this.target});

  final TavernProtectionEditTarget target;

  @override
  State<TavernProtectionSheet> createState() => _TavernProtectionSheetState();
}

class _TavernProtectionSheetState extends State<TavernProtectionSheet> {
  late final ChatService _chat;
  late final TavernSettings _settings;
  late final String? _conversationId;
  late TavernProtectionConfig _config;
  late bool _hasOverride;
  late final TextEditingController _aliasController;
  late final TextEditingController _scopeController;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _chat = context.read<ChatService>();
    _settings = context.read<TavernSettings>();
    _conversationId = _chat.currentConversationId;
    final extras = _conversationId == null
        ? const <String, dynamic>{}
        : _chat.getConversation(_conversationId)?.extras ??
              const <String, dynamic>{};
    final preset = _effectivePreset(extras);
    final resolved =
        TavernProtectionResolver.resolve(
          preset: preset,
          conversationExtras: extras,
          globalOverride: _settings.protectionDefault,
        ) ??
        TavernProtectionProfile.luke467;
    _config = resolved;
    _hasOverride = widget.target == TavernProtectionEditTarget.conversation
        ? extras.containsKey(TavernProtectionResolver.conversationExtraKey)
        : _settings.protectionDefault != null;
    _aliasController = TextEditingController(text: _config.modelAlias);
    _scopeController = TextEditingController(text: _config.scopeList);
  }

  ChatPreset? _effectivePreset(Map<String, dynamic> extras) {
    try {
      final assistant = context.read<AssistantProvider>().currentAssistant;
      final presets = context.read<PresetProvider>();
      final id = PresetBinding.resolvePresetId(
        assistant: assistant,
        conversationExtras: extras,
        globalPresetId: presets.activePresetId,
      );
      return id == null ? null : presets.byId(id);
    } catch (_) {
      return null;
    }
  }

  @override
  void dispose() {
    _aliasController.dispose();
    _scopeController.dispose();
    super.dispose();
  }

  void _update(TavernProtectionConfig next) {
    setState(() => _config = next);
  }

  String? _latestRouteLabel(AppLocalizations l10n) {
    final checks = _settings.routeChecks;
    if (checks.isEmpty) return null;
    final latest = checks.first;
    final verdict = switch (latest.verdict) {
      TavernRouteVerdict.match => l10n.tavernRouteVerdictMatch,
      TavernRouteVerdict.mismatch => l10n.tavernRouteVerdictMismatch,
      TavernRouteVerdict.unverified => l10n.tavernRouteVerdictUnverified,
    };
    final model = latest.servedModel.trim().isNotEmpty
        ? latest.servedModel
        : latest.expectedModel;
    return '${l10n.tavernRouteLatest}：$verdict'
        '${model.trim().isEmpty ? '' : ' · $model'}';
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final l10n = AppLocalizations.of(context)!;
    final config = _config.copyWith(
      modelAlias: _aliasController.text.trim(),
      scopeList: _scopeController.text.trim(),
    );
    if (widget.target == TavernProtectionEditTarget.global) {
      await _settings.setProtectionDefault(config);
    } else {
      final id = _conversationId;
      if (id == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.tavernProtectionNeedConversation)),
        );
        setState(() => _saving = false);
        return;
      }
      await _chat.updateConversationExtras(id, (extras) {
        extras[TavernProtectionResolver.conversationExtraKey] = config.toJson();
        return extras;
      });
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.tavernProtectionSaved)));
  }

  Future<void> _reset() async {
    final l10n = AppLocalizations.of(context)!;
    if (widget.target == TavernProtectionEditTarget.global) {
      await _settings.setProtectionDefault(null);
    } else {
      final id = _conversationId;
      if (id == null) return;
      await _chat.updateConversationExtras(id, (extras) {
        extras.remove(TavernProtectionResolver.conversationExtraKey);
        return extras;
      });
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(l10n.tavernProtectionSaved)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final autoRetry = context
        .watch<SettingsProvider>()
        .autoRetryOptions
        .enabled;
    return FormSheet(
      title: l10n.tavernProtectionTitle,
      actions: FormSheetActions(
        cancelLabel: l10n.tavernProtectionCancel,
        confirmLabel: l10n.tavernProtectionSave,
        onCancel: () => Navigator.of(context).pop(),
        onConfirm: _saving ? null : _save,
        busy: _saving,
      ),
      children: [
        _SwitchRow(
          label: l10n.tavernProtectionEnabled,
          hint: l10n.tavernProtectionEnabledHint,
          value: _config.enabled,
          onChanged: (value) => _update(_config.copyWith(enabled: value)),
        ),
        _SectionHeader(l10n.tavernProtectionRoute),
        _SwitchRow(
          label: l10n.tavernProtectionPin,
          hint: l10n.tavernProtectionPinHint,
          value: _config.pinRoute,
          onChanged: (value) => _update(_config.copyWith(pinRoute: value)),
        ),
        _SwitchRow(
          label: l10n.tavernProtectionVerify,
          hint: l10n.tavernProtectionVerifyHint,
          value: _config.verifyModel,
          onChanged: (value) => _update(_config.copyWith(verifyModel: value)),
        ),
        IosFormTextField(
          label: l10n.tavernProtectionModelAlias,
          hintText: l10n.tavernProtectionModelAliasHint,
          controller: _aliasController,
          outerPadding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
        ),
        _ChoiceRow<TavernProtectionScope>(
          label: l10n.tavernProtectionScope,
          value: _config.scope,
          options: const [
            TavernProtectionScope.all,
            TavernProtectionScope.only,
            TavernProtectionScope.skip,
          ],
          labelOf: (scope) => switch (scope) {
            TavernProtectionScope.all => l10n.tavernProtectionScopeAll,
            TavernProtectionScope.only => l10n.tavernProtectionScopeOnly,
            TavernProtectionScope.skip => l10n.tavernProtectionScopeSkip,
          },
          onChanged: (scope) => _update(_config.copyWith(scope: scope)),
        ),
        if (_config.scope != TavernProtectionScope.all)
          IosFormTextField(
            label: l10n.tavernProtectionScopeListHint,
            hintText: 'gemini, claude',
            controller: _scopeController,
            outerPadding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
          ),
        if (_latestRouteLabel(l10n) case final latest?)
          _HintText(latest, icon: Lucide.Route),
        _HintText(l10n.tavernProtectionScopeHint),
        _HintText(
          autoRetry
              ? l10n.tavernProtectionAutoRetryOn
              : l10n.tavernProtectionAutoRetryOff,
          icon: Lucide.Zap,
        ),
        _SectionHeader(l10n.tavernProtectionJail),
        _ChoiceRow<TavernJailTier>(
          label: l10n.tavernProtectionJail,
          value: _config.jail,
          options: TavernJailTier.values,
          labelOf: (tier) => switch (tier) {
            TavernJailTier.off => l10n.tavernProtectionJailOff,
            TavernJailTier.safe => l10n.tavernProtectionJailSafe,
            TavernJailTier.strong => l10n.tavernProtectionJailStrong,
            TavernJailTier.supreme => l10n.tavernProtectionJailSupreme,
            TavernJailTier.only => l10n.tavernProtectionJailOnly,
          },
          onChanged: (tier) => _update(_config.copyWith(jail: tier)),
        ),
        _SectionHeader(l10n.tavernProtectionTruncation),
        _SwitchRow(
          label: l10n.tavernProtectionTruncationEnabled,
          value: _config.truncation.enabled,
          onChanged: (value) => _update(
            _config.copyWith(
              truncation: _config.truncation.copyWith(enabled: value),
            ),
          ),
        ),
        _ChoiceRow<int>(
          label: l10n.tavernProtectionLengthAnchor,
          value: _config.truncation.resolvedLengthAnchor,
          options: const [0, 800, 1200, 1800],
          labelOf: (anchor) =>
              anchor == 0 ? l10n.tavernProtectionLengthOff : '$anchor',
          onChanged: (anchor) => _update(
            _config.copyWith(
              truncation: _config.truncation.copyWith(lengthAnchor: anchor),
            ),
          ),
        ),
        _ChoiceRow<int>(
          label: l10n.tavernProtectionContinueRounds,
          value: _config.truncation.continueRounds,
          options: const [0, 1, 2, 3, 4],
          labelOf: (rounds) => '$rounds',
          onChanged: (rounds) => _update(
            _config.copyWith(
              truncation: _config.truncation.copyWith(continueRounds: rounds),
            ),
          ),
        ),
        _SectionHeader(l10n.tavernProtectionNarrative),
        _ChoiceRow<TavernNarrativeTier>(
          label: l10n.tavernProtectionCharm,
          value: _config.charm,
          options: TavernNarrativeTier.values,
          labelOf: (tier) => switch (tier) {
            TavernNarrativeTier.off => l10n.tavernProtectionNarrativeOff,
            TavernNarrativeTier.lite => l10n.tavernProtectionNarrativeLite,
            TavernNarrativeTier.mid => l10n.tavernProtectionNarrativeMid,
            TavernNarrativeTier.full => l10n.tavernProtectionNarrativeFull,
          },
          onChanged: (tier) => _update(_config.copyWith(charm: tier)),
        ),
        _ChoiceRow<TavernNarrativeTier>(
          label: l10n.tavernProtectionKnow,
          value: _config.know,
          options: TavernNarrativeTier.values,
          labelOf: (tier) => switch (tier) {
            TavernNarrativeTier.off => l10n.tavernProtectionNarrativeOff,
            TavernNarrativeTier.lite => l10n.tavernProtectionNarrativeLite,
            TavernNarrativeTier.mid => l10n.tavernProtectionNarrativeMid,
            TavernNarrativeTier.full => l10n.tavernProtectionNarrativeFull,
          },
          onChanged: (tier) => _update(_config.copyWith(know: tier)),
        ),
        if (_hasOverride)
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _saving ? null : _reset,
              icon: const Icon(Lucide.RotateCcw, size: 16),
              label: Text(
                widget.target == TavernProtectionEditTarget.global
                    ? l10n.tavernProtectionResetGlobal
                    : l10n.tavernProtectionResetConversation,
              ),
            ),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Sheet pieces
// ---------------------------------------------------------------------------

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          text,
          style: TextStyle(
            fontSize: 12,
            fontWeight: AppFontWeights.semibold,
            color: cs.primary,
          ),
        ),
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: const TextStyle(fontSize: 14)),
                if (hint != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      hint!,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.3,
                        color: cs.onSurface.withValues(alpha: 0.55),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          IosSwitch(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}

class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.label,
    required this.value,
    required this.options,
    required this.labelOf,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> options;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 14)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final option in options)
                IosCardPress(
                  baseColor: option == value
                      ? cs.primary.withValues(alpha: 0.16)
                      : cs.onSurface.withValues(alpha: 0.05),
                  borderRadius: BorderRadius.circular(9),
                  onTap: () {
                    Haptics.light();
                    onChanged(option);
                  },
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  child: Text(
                    labelOf(option),
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: option == value
                          ? AppFontWeights.semibold
                          : null,
                      color: option == value ? cs.primary : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HintText extends StatelessWidget {
  const _HintText(this.text, {this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: cs.onSurface.withValues(alpha: 0.45)),
            const SizedBox(width: 5),
          ],
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: cs.onSurface.withValues(alpha: 0.55),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
