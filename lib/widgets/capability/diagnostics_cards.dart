import 'package:flutter/material.dart';
import '../../models/app_models.dart';
import '../../l10n/l10n.dart';
import '../../widgets/common_widgets.dart';
import 'capability_sheet.dart';

class SyncStatusSection extends StatelessWidget {
  const SyncStatusSection({super.key, required this.c, required this.sheet});

  final YxPalette c;
  final CapabilitySheet sheet;

  String _state({
    required AppLocalizations l10n,
    required bool loading,
    required bool ready,
    required String? error,
  }) {
    if (loading) return l10n.readingStatus;
    if (error != null) return l10n.failedStatus(error);
    return ready ? l10n.syncedStatus : l10n.pendingSyncStatus;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final mobileState = sheet.pollingMobile
        ? l10n.pollingStatus
        : sheet.mobileError != null
        ? l10n.failedStatus(sheet.mobileError!)
        : sheet.mobileActive
        ? l10n.activatedStatus
        : l10n.pendingActivationStatus;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.syncStatusTitle,
            style: serif(c, 15, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            l10n.syncChatStatus(
              _state(
                l10n: l10n,
                loading: sheet.loadingHistory,
                ready: sheet.historyLoaded,
                error: sheet.historyError,
              ),
            ),
            style: mono(c, 11, color: c.ink2),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.syncGardenStatus(
              _state(
                l10n: l10n,
                loading: sheet.loadingGarden,
                ready: sheet.gardenLoaded,
                error: sheet.gardenError,
              ),
            ),
            style: mono(c, 11, color: c.ink2),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.syncMobileStatus(
              mobileState,
              sheet.mobileReceivedCount > 0
                  ? l10n.syncReceivedSuffix(sheet.mobileReceivedCount)
                  : '',
            ),
            style: mono(c, 11, color: c.ink2),
          ),
          if (sheet.lastMobileContent != null) ...[
            const SizedBox(height: 4),
            Text(
              l10n.syncLatestMessage(sheet.lastMobileContent!),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: mono(c, 11, color: c.ink2),
            ),
          ],
        ],
      ),
    );
  }
}

class BackendDiagnosticsCard extends StatelessWidget {
  const BackendDiagnosticsCard({
    super.key,
    required this.c,
    required this.diagnostics,
    required this.error,
    required this.loading,
    required this.onRefresh,
  });

  final YxPalette c;
  final BackendDiagnostics? diagnostics;
  final String? error;
  final bool loading;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final d = diagnostics;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(bottom: BorderSide(color: c.surfaceEdge)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.storage_outlined, color: c.ink2, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  context.l10n.backendDiagnosticsTitle,
                  style: serif(c, 16, weight: FontWeight.w500),
                ),
              ),
              OutlinedButton.icon(
                onPressed: loading ? null : onRefresh,
                icon: loading
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: c.character,
                        ),
                      )
                    : const Icon(Icons.refresh_rounded, size: 16),
                label: Text(context.l10n.readAction),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (error != null)
            Text(
              context.l10n.readFailedMessage(error!),
              style: mono(c, 10.5, color: c.danger),
            )
          else if (d != null) ...[
            _highlightRow(
              label: context.l10n.diagnosticBackendNode,
              value: d.backendBase,
              highlight: false,
            ),
            if (d.dataPathForbidden)
              _infoRow(
                context.l10n.diagnosticDataPath,
                context.l10n.diagnosticNoPermission,
              )
            else if (d.dataPathError != null)
              _errorRow(
                context,
                context.l10n.diagnosticDataPath,
                d.dataPathError!,
              )
            else
              _highlightRow(
                label: context.l10n.diagnosticDataPath,
                value: d.dataPath ?? '—',
                highlight: d.dataPathIsSandbox,
                highlightSuffix: d.dataPathIsSandbox
                    ? context.l10n.sandboxSuffix
                    : null,
              ),
            const SizedBox(height: 6),
            if (d.statusSummaryError != null)
              _errorRow(
                context,
                context.l10n.diagnosticModel,
                d.statusSummaryError!,
              )
            else if (d.statusSummary != null) ...[
              if (d.statusSummary!.llmModel != null)
                _infoRow(
                  context.l10n.diagnosticModel,
                  [
                    d.statusSummary!.llmModel!,
                    if (d.statusSummary!.llmProvider != null)
                      d.statusSummary!.llmProvider!,
                  ].join(' · '),
                ),
              if (d.statusSummary!.shortTermRounds != null)
                _infoRow(
                  context.l10n.diagnosticShortTermRounds,
                  '${d.statusSummary!.shortTermRounds}',
                ),
            ],
            if (d.activeCharacterError != null)
              _errorRow(
                context,
                context.l10n.diagnosticCharacterCard,
                d.activeCharacterError!,
              )
            else if (d.activeCharacter != null)
              _infoRow(
                context.l10n.diagnosticCharacterCard,
                d.activeCharacter!.display,
              ),
            if (d.lorebookError != null)
              _errorRow(
                context,
                context.l10n.diagnosticLorebook,
                d.lorebookError!,
              )
            else if (d.lorebookCount != null)
              _infoRow(
                context.l10n.diagnosticLorebook,
                context.l10n.diagnosticEntries(d.lorebookCount ?? 0),
              ),
            if (d.jailbreakError != null)
              _errorRow(
                context,
                context.l10n.diagnosticJailbreak,
                d.jailbreakError!,
              )
            else if (d.jailbreakCount != null)
              _infoRow(
                context.l10n.diagnosticJailbreak,
                context.l10n.diagnosticEntries(d.jailbreakCount ?? 0),
              ),
            if (d.dreamSettingsError != null)
              _errorRow(
                context,
                context.l10n.diagnosticDream,
                d.dreamSettingsError!,
              )
            else if (d.dreamSettings != null) ...[
              _infoRow(
                context.l10n.diagnosticDreamLorebook,
                d.dreamSettings!.enableDreamLorebook == true
                    ? context.l10n.enabledShortStatus
                    : context.l10n.disabledShortStatus,
              ),
              if (d.dreamSettings!.worldLayer != null)
                _infoRow(
                  context.l10n.diagnosticDreamLayer,
                  d.dreamSettings!.worldLayer!,
                ),
              if (d.dreamSettings!.jailbreakPreset != null)
                _infoRow(
                  context.l10n.diagnosticDreamJailbreak,
                  d.dreamSettings!.jailbreakPreset!,
                ),
            ],
            if (d.phoneControlStatusError != null)
              _errorRow(
                context,
                context.l10n.diagnosticPhoneControlTool,
                d.phoneControlStatusError!,
              )
            else if (d.phoneControlStatus != null) ...[
              _infoRow(
                context.l10n.diagnosticPhoneControlTool,
                d.phoneControlStatus!.toolEnabled
                    ? context.l10n.enabledShortStatus
                    : context.l10n.disabledShortStatus,
                danger: !d.phoneControlStatus!.toolEnabled,
              ),
              _infoRow(
                context.l10n.diagnosticPhoneControlVision,
                d.phoneControlStatus!.visionConfigured
                    ? context.l10n.enabledShortStatus
                    : context.l10n.disabledShortStatus,
                danger: !d.phoneControlStatus!.visionConfigured,
              ),
            ],
          ],
        ],
      ),
    );
  }

  Widget _highlightRow({
    required String label,
    required String value,
    required bool highlight,
    String? highlightSuffix,
  }) {
    final color = highlight ? c.danger : c.ink2;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: RichText(
        text: TextSpan(
          style: mono(c, 11, color: c.ink3),
          children: [
            TextSpan(
              text: '$label：',
              style: mono(c, 11, color: c.ink3),
            ),
            TextSpan(
              text: value,
              style: mono(
                c,
                11,
                color: color,
                weight: highlight ? FontWeight.w700 : FontWeight.normal,
              ),
            ),
            if (highlightSuffix != null)
              TextSpan(
                text: highlightSuffix,
                style: mono(c, 11, color: c.danger, weight: FontWeight.w700),
              ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool danger = false}) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text(
        '$label：$value',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: mono(c, 10.5, color: danger ? c.danger : c.ink3),
      ),
    );
  }

  Widget _errorRow(BuildContext context, String label, String message) {
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Text(
        context.l10n.diagnosticReadError(label, message),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: mono(c, 10.5, color: c.danger),
      ),
    );
  }
}
