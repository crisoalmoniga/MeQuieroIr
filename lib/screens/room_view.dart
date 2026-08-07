import 'package:flutter/material.dart';

import '../models/member.dart';
import '../theme/colors.dart';
import '../widgets/door_animation.dart';
import '../widgets/member_tile.dart';

class RoomView extends StatelessWidget {
  const RoomView({
    super.key,
    required this.code,
    required this.withStatus,
    required this.myDeviceId,
    required this.ready,
    required this.copied,
    required this.iVoted,
    required this.onCopyCode,
    required this.onShareCode,
    required this.onToggleVote,
    required this.onLeaveRoom,
  });

  final String code;
  final List<MemberStatus> withStatus;
  final String myDeviceId;
  final bool ready;
  final bool copied;
  final bool iVoted;
  final VoidCallback onCopyCode;
  final VoidCallback onShareCode;
  final VoidCallback onToggleVote;
  final VoidCallback onLeaveRoom;

  @override
  Widget build(BuildContext context) {
    final activeCount = withStatus.where((m) => !m.away).length;
    final awayCount = withStatus.length - activeCount;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 380),
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            child: Column(
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: onCopyCode,
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              code,
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontFamily: 'monospace',
                                fontSize: 16,
                                letterSpacing: 6,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(
                              copied ? Icons.check : Icons.copy,
                              size: 15,
                              color:
                                  copied ? AppColors.cyan : AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: onShareCode,
                      tooltip: 'Compartir código',
                      icon: const Icon(
                        Icons.ios_share,
                        size: 17,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DoorAnimation(ready: ready),
                const SizedBox(height: 12),
                Text(
                  ready
                      ? '¡Listos! Todos quieren irse.'
                      : 'Esperando que el grupo esté listo',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: ready ? AppColors.magenta : AppColors.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 24),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.05)),
                  ),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.groups_outlined,
                              size: 14,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '$activeCount activos · $awayCount ausentes',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      for (final status in withStatus) ...[
                        Divider(
                          height: 1,
                          color: Colors.white.withValues(alpha: 0.05),
                        ),
                        MemberTile(
                          status: status,
                          isMe: status.deviceId == myDeviceId,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                _VoteButton(voted: iVoted, onPressed: onToggleVote),
                const SizedBox(height: 8),
                TextButton.icon(
                  onPressed: onLeaveRoom,
                  icon: const Icon(
                    Icons.logout,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  label: const Text(
                    'Salir del grupo',
                    style: TextStyle(color: AppColors.textMuted, fontSize: 14),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VoteButton extends StatelessWidget {
  const _VoteButton({required this.voted, required this.onPressed});

  final bool voted;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: voted ? Colors.transparent : AppColors.magenta,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onPressed,
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 15),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: voted
                ? Border.all(color: AppColors.magenta, width: 1.5)
                : null,
          ),
          child: Text(
            voted ? 'Ya no quiero irme' : 'Me quiero ir',
            style: TextStyle(
              color: voted ? AppColors.magenta : AppColors.background,
              fontWeight: FontWeight.w600,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }
}
