import 'package:flutter/material.dart';

/// Simple Profile & Security modal sheet accessible from the top AppBar.
class ProfileSheet extends StatelessWidget {
  final String name;
  final String email;
  final String role;
  final bool patternEnabled;
  final VoidCallback? onLockNow;
  final VoidCallback onOpenUpdates;
  final VoidCallback? onSignOut;

  const ProfileSheet({
    super.key,
    required this.name,
    required this.email,
    required this.role,
    required this.patternEnabled,
    this.onLockNow,
    required this.onOpenUpdates,
    this.onSignOut,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 24,
                  backgroundColor: theme.colorScheme.primaryContainer,
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'U',
                    style: TextStyle(
                      color: theme.colorScheme.onPrimaryContainer,
                      fontWeight: FontWeight.bold,
                      fontSize: 20,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      if (email.isNotEmpty)
                        Text(email, style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
                Chip(label: Text(role.toUpperCase())),
              ],
            ),
            const Divider(height: 28),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.system_update),
              title: const Text('App Updates'),
              subtitle: const Text('Check latest APK release & notes'),
              onTap: () {
                Navigator.pop(context);
                onOpenUpdates();
              },
            ),
            if (patternEnabled && onLockNow != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.lock_outline),
                title: const Text('Lock App Now'),
                subtitle: const Text('Require 3×3 pattern lock to reopen'),
                onTap: () {
                  Navigator.pop(context);
                  onLockNow!();
                },
              ),
            if (onSignOut != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(Icons.logout, color: theme.colorScheme.error),
                title: Text(
                  'Sign Out',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                onTap: () {
                  Navigator.pop(context);
                  onSignOut!();
                },
              ),
          ],
        ),
      ),
    );
  }
}
