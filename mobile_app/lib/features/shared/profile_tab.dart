import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/config.dart';
import 'medical_disclaimer.dart';
import 'release_notes_screen.dart';

/// Simple Profile & Security modal sheet accessible from the top AppBar.
class ProfileSheet extends StatelessWidget {
  static const MethodChannel _platformChannel = MethodChannel(
    'com.iasomed.mobile/platform',
  );

  final String name;
  final String email;
  final String role;
  final bool patternEnabled;
  final bool playStoreBuild;
  final VoidCallback? onLockNow;
  final VoidCallback? onOpenUpdates;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onDeleteAccount;
  final Future<bool> Function(String url)? openExternalUrl;

  const ProfileSheet({
    super.key,
    required this.name,
    required this.email,
    required this.role,
    required this.patternEnabled,
    this.playStoreBuild = AppConfig.playStoreBuild,
    this.onLockNow,
    this.onOpenUpdates,
    this.onSignOut,
    this.onDeleteAccount,
    this.openExternalUrl,
  });

  Future<void> _openPrivacyPolicy(BuildContext context) async {
    const url = AppConfig.privacyPolicyUrl;
    var opened = false;
    try {
      if (openExternalUrl != null) {
        opened = await openExternalUrl!(url);
      } else {
        final res = await _platformChannel.invokeMethod<bool>(
          'openExternalUrl',
          {'url': url},
        );
        opened = res == true;
      }
    } catch (_) {
      opened = false;
    }

    if (opened) return;

    await Clipboard.setData(const ClipboardData(text: url));
    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Privacy Policy link copied: $url'),
      ),
    );
  }

  Future<void> _shareApp(BuildContext context) async {
    final message = AppConfig.shareMessageFor(playStoreBuild: playStoreBuild);
    final shareUrl = AppConfig.shareUrlFor(playStoreBuild: playStoreBuild);
    var shared = false;

    try {
      final res = await _platformChannel.invokeMethod<bool>(
        'shareText',
        {
          'text': message,
          'subject': 'IASO Med — Health Companion',
        },
      );
      shared = res == true;
    } on MissingPluginException {
      shared = false;
    } on PlatformException {
      shared = false;
    } catch (_) {
      shared = false;
    }

    if (shared) return;

    try {
      await Clipboard.setData(ClipboardData(text: shareUrl));
    } catch (_) {}

    if (!context.mounted) return;
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(
      const SnackBar(
        content: Text('Share link copied to clipboard.'),
      ),
    );
  }

  Future<void> _confirmDeleteAccount(BuildContext context) async {
    final deleteCallback = onDeleteAccount;
    if (deleteCallback == null) return;

    final deleted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DeleteAccountDialog(onConfirmDelete: deleteCallback),
    );

    if (deleted == true && context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showUpdates = !playStoreBuild && onOpenUpdates != null;
    final showDeleteAccount =
        onDeleteAccount != null && role.toLowerCase() != 'admin';

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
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
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (email.isNotEmpty)
                        Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 110),
                  child: Chip(
                    label: Text(
                      role.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            if (showUpdates)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.system_update),
                title: const Text('App Updates'),
                subtitle: const Text('Check latest APK release & notes'),
                onTap: () {
                  Navigator.pop(context);
                  onOpenUpdates!();
                },
              ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.article_outlined),
              title: const Text('Release Notes & Changes'),
              subtitle: const Text('Read-only history of every app update'),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const ReleaseNotesScreen(),
                  ),
                );
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.share_outlined),
              title: const Text('Share IASO Med'),
              subtitle: const Text('Send app link to family or friends'),
              onTap: () => _shareApp(context),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: const Text('Privacy Policy'),
              subtitle: const Text(AppConfig.privacyPolicyUrl),
              onTap: () => _openPrivacyPolicy(context),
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
            const SizedBox(height: 8),
            const MedicalDisclaimerBanner(compact: true),
            if (onSignOut != null) ...[
              const SizedBox(height: 8),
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
            if (showDeleteAccount)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  Icons.delete_forever_outlined,
                  color: theme.colorScheme.error,
                ),
                title: Text(
                  'Delete Account',
                  style: TextStyle(
                    color: theme.colorScheme.error,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: const Text('Permanently erase account & health data'),
                onTap: () => _confirmDeleteAccount(context),
              ),
          ],
        ),
      ),
    );
  }
}

class _DeleteAccountDialog extends StatefulWidget {
  final Future<void> Function() onConfirmDelete;

  const _DeleteAccountDialog({required this.onConfirmDelete});

  @override
  State<_DeleteAccountDialog> createState() => _DeleteAccountDialogState();
}

class _DeleteAccountDialogState extends State<_DeleteAccountDialog> {
  final _confirmController = TextEditingController();
  bool _deleting = false;
  String? _error;

  @override
  void dispose() {
    _confirmController.dispose();
    super.dispose();
  }

  bool get _canDelete =>
      !_deleting && _confirmController.text.trim() == 'DELETE';

  Future<void> _submit() async {
    if (!_canDelete) return;
    setState(() {
      _deleting = true;
      _error = null;
    });

    try {
      await widget.onConfirmDelete();
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _deleting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Delete Account?'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'This permanently deletes your profile, medical reports, appointments, '
              'and messages. This action cannot be undone.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmController,
              enabled: !_deleting,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Type DELETE to confirm',
                border: OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: TextStyle(
                  color: theme.colorScheme.error,
                  fontSize: 12.5,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _deleting ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          ),
          onPressed: _canDelete ? _submit : null,
          child: _deleting
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: theme.colorScheme.onError,
                  ),
                )
              : const Text('Delete Forever'),
        ),
      ],
    );
  }
}
