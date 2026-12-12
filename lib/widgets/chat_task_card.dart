import 'package:flutter/material.dart';
import '../models/chat_task.dart';
import '../models/app_models.dart';
import '../l10n/l10n.dart';

class ChatTaskCard extends StatelessWidget {
  const ChatTaskCard({
    super.key,
    required this.task,
    required this.unavailable,
    required this.c,
    required this.refresh,
  });
  final ChatTask task;
  final bool unavailable;
  final YxPalette c;
  final VoidCallback refresh;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final status = unavailable ? ChatTaskState.unknown : task.state;
    final (icon, label, color) = switch (status) {
      ChatTaskState.queued => (Icons.schedule_rounded, l.chatJobQueued, c.ink2),
      ChatTaskState.running => (
        Icons.timelapse_rounded,
        l.chatJobRunning,
        c.characterDeep,
      ),
      ChatTaskState.waitingUser => (
        Icons.pan_tool_outlined,
        l.chatJobWaiting,
        c.warn,
      ),
      ChatTaskState.succeeded => (
        Icons.check_circle_outline,
        l.chatJobDone,
        c.ok,
      ),
      ChatTaskState.failed => (Icons.error_outline, l.chatJobFailed, c.danger),
      ChatTaskState.cancelled => (
        Icons.remove_circle_outline,
        l.chatJobCancelled,
        c.ink3,
      ),
      ChatTaskState.unknown => (
        Icons.help_outline_rounded,
        l.chatJobUnknown,
        c.ink2,
      ),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: c.surfaceSoft,
          border: Border.all(color: c.surfaceEdge),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 10),
          child: Row(
            children: [
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      task.summary.isEmpty ? l.chatJobLabel : task.summary,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.ink1,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(label, style: TextStyle(color: color, fontSize: 13)),
                  ],
                ),
              ),
              if (!status.terminal || task.reply == null)
                IconButton(
                  onPressed: refresh,
                  tooltip: l.chatJobRefresh,
                  icon: Icon(Icons.refresh_rounded, color: c.ink2, size: 20),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
