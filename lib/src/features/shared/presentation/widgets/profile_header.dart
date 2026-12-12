import 'package:flutter/material.dart';

import '../../../../core/widgets/display/app_status_chip.dart';
import 'profile_avatar.dart';

class ProfileHeader extends StatelessWidget {
  const ProfileHeader({
    super.key,
    required this.displayName,
    required this.subtitle,
    required this.statusLabel,
    required this.avatarUrl,
    required this.initials,
    this.refreshAvatarUrl,
  });

  final String displayName;
  final String subtitle;
  final String statusLabel;
  final String avatarUrl;
  final String initials;
  final Future<String> Function()? refreshAvatarUrl;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SizedBox(
      height: 204,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            top: 112,
            child: ColoredBox(color: scheme.surface),
          ),
          const Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: 112,
            child: ColoredBox(color: Colors.black),
          ),
          Positioned(
            right: 14,
            top: 14,
            child: AppStatusChip(label: statusLabel),
          ),
          Positioned(
            left: 16,
            top: 74,
            child: ProfileAvatar(
              avatarUrl: avatarUrl,
              refreshUrl: refreshAvatarUrl,
              fallbackText: initials,
            ),
          ),
          Positioned(
            left: 124,
            right: 16,
            top: 140,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  displayName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.08,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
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
