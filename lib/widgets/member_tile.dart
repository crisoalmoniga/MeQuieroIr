import 'package:flutter/material.dart';

import '../models/member.dart';
import '../theme/colors.dart';

class MemberTile extends StatelessWidget {
  const MemberTile({super.key, required this.status, required this.isMe});

  final MemberStatus status;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final dotColor = status.away
        ? AppColors.awayDot
        : (status.voted ? AppColors.magenta : AppColors.cyan);
    final nameColor = status.away ? AppColors.awayText : AppColors.textPrimary;
    final label = status.away
        ? 'ausente'
        : (status.voted ? 'quiere irse' : 'acá');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dotColor,
                  boxShadow: status.away
                      ? null
                      : [BoxShadow(color: dotColor, blurRadius: 8)],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                isMe ? '${status.name} (vos)' : status.name,
                style: TextStyle(color: nameColor, fontSize: 14),
              ),
            ],
          ),
          Text(
            label,
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}
