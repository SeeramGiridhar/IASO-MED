import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import '../../core/config.dart';
import '../../core/updater.dart';

/// Dedicated in-app Updates tab (PC-PHONE- style):
/// - Play Store builds (`playStoreBuild == true`) show a safe Google Play notice with zero APK downloads.
/// - Standard builds: Current version + Check Now + live progress + release history.
class UpdatesTab extends StatefulWidget {
  final void Function(AppReleaseInfo? update)? onUpdateFound;
  final bool playStoreBuild;
  final AppUpdater? updater;

  const UpdatesTab({
    super.key,
    this.onUpdateFound,
    this.playStoreBuild = AppConfig.playStoreBuild,
    this.updater,
  });

  @override
  State<UpdatesTab> createState() => _UpdatesTabState();
}

class _UpdatesTabState extends State<UpdatesTab> {
  late final AppUpdater _updater =
      widget.updater ?? AppUpdater(playStoreBuild: widget.playStoreBuild);
  String _currentVersion = '1.0.0';
  String _buildNumber = '1';
  List<AppReleaseInfo> _releases = const [];
  AppReleaseInfo? _availableUpdate;
  bool _checking = false;
  bool _downloading = false;
  String? _downloadingTag;
  UpdateProgress? _progress;
  String? _statusMessage;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (!widget.playStoreBuild) {
      _loadAndCheck();
    }
  }

  Future<void> _loadAndCheck() async {
    if (widget.playStoreBuild) return;

    setState(() {
      _checking = true;
      _error = null;
      _statusMessage = null;
    });

    try {
      final info = await PackageInfo.fromPlatform();
      final releases = await _updater.fetchReleases(limit: 15);

      AppReleaseInfo? newer;
      if (releases.isNotEmpty) {
        final latest = releases.first;
        if (compareVersions(latest.tagName, info.version) > 0) {
          newer = latest;
        }
      }

      if (!mounted) return;
      setState(() {
        _currentVersion = info.version;
        _buildNumber = info.buildNumber;
        _releases = releases;
        _availableUpdate = newer;
        _statusMessage = releases.isEmpty
            ? 'No updates published yet. Future releases will appear automatically here.'
            : (newer != null
                ? 'New version ${newer.tagName} is ready to download!'
                : 'You are on the latest version.');
      });
      widget.onUpdateFound?.call(newer);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _installRelease(AppReleaseInfo release) async {
    if (widget.playStoreBuild) return;

    final granted = await _updater.ensureNotificationPermission();
    if (!mounted) return;
    if (!granted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Notification permission denied — download progress will still show right here.',
          ),
        ),
      );
    }

    setState(() {
      _downloading = true;
      _downloadingTag = release.tagName;
      _progress = UpdateProgress(
        fraction: 0,
        receivedBytes: 0,
        totalBytes: release.apkSizeBytes,
        bytesPerSecond: 0,
      );
      _error = null;
    });

    try {
      await _updater.downloadAndInstall(
        release,
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
      );
      if (!mounted) return;
      setState(() {
        _statusMessage =
            'Installer opened for ${release.tagName}. Tap Update to keep your data.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
          _downloadingTag = null;
        });
      }
    }
  }

  String _formatIst(DateTime? utc) {
    if (utc == null) return 'Date unavailable';
    final ist = utc.toUtc().add(const Duration(hours: 5, minutes: 30));
    final dd = ist.day.toString().padLeft(2, '0');
    final mm = ist.month.toString().padLeft(2, '0');
    final hh = ist.hour.toString().padLeft(2, '0');
    final min = ist.minute.toString().padLeft(2, '0');
    return '$dd/$mm/${ist.year} • $hh:$min IST';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    if (widget.playStoreBuild) {
      return ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.shop_outlined, size: 28, color: theme.colorScheme.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Google Play Updates',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Updates are managed automatically by Google Play.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return RefreshIndicator(
      onRefresh: _loadAndCheck,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.system_update, size: 30),
                          const SizedBox(width: 12),
                          Flexible(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'IASO Med Updater',
                                  style: theme.textTheme.titleMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Text('Installed: v$_currentVersion (Build $_buildNumber)'),
                              ],
                            ),
                          ),
                        ],
                      ),
                      FilledButton.tonalIcon(
                        onPressed: _checking || _downloading ? null : _loadAndCheck,
                        icon: _checking
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.refresh, size: 18),
                        label: const Text(
                          'Check Now',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.verified_user_outlined, size: 16, color: theme.colorScheme.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'In-place updates enabled • SHA-256 verified • Data & login stay safe',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _statusMessage!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: _availableUpdate != null
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                  if (_downloading && _progress != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Downloading ${_downloadingTag ?? 'update'}… (also visible in notifications)',
                      style: theme.textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(value: _progress!.fraction > 0 ? _progress!.fraction : null),
                    const SizedBox(height: 6),
                    Text(
                      _progress!.summaryLine,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (_availableUpdate != null && !_downloading) ...[
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: () => _installRelease(_availableUpdate!),
                        icon: const Icon(Icons.download_rounded),
                        label: Text(
                          'Download & Install ${_availableUpdate!.tagName} (${_availableUpdate!.formattedSize})',
                          textAlign: TextAlign.center,
                          softWrap: true,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'All Updates & Changes',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          if (_releases.isEmpty && !_checking)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Every future version (v1.0.1, v1.0.2, …) will appear here with release notes, APK size, live download speed, and SHA-256 verification — no need to visit GitHub.',
                ),
              ),
            ),
          for (final release in _releases)
            _ReleaseHistoryCard(
              release: release,
              isInstalled: compareVersions(release.tagName, _currentVersion) == 0,
              isNewer: compareVersions(release.tagName, _currentVersion) > 0,
              formattedDate: _formatIst(release.publishedAt),
              disabled: _downloading,
              onInstall: () => _installRelease(release),
            ),
        ],
      ),
    );
  }
}

class _ReleaseHistoryCard extends StatelessWidget {
  final AppReleaseInfo release;
  final bool isInstalled;
  final bool isNewer;
  final String formattedDate;
  final bool disabled;
  final VoidCallback onInstall;

  const _ReleaseHistoryCard({
    required this.release,
    required this.isInstalled,
    required this.isNewer,
    required this.formattedDate,
    required this.disabled,
    required this.onInstall,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final bullets = release.changeLines;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  release.title,
                  style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                if (isInstalled)
                  Chip(
                    label: const Text('INSTALLED'),
                    backgroundColor: theme.colorScheme.secondaryContainer,
                  )
                else if (isNewer)
                  Chip(
                    label: const Text('NEW'),
                    backgroundColor: theme.colorScheme.primaryContainer,
                  )
                else
                  Chip(label: Text(release.tagName)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${release.tagName} • $formattedDate • ${release.formattedSize}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            if (bullets.isNotEmpty) ...[
              const SizedBox(height: 10),
              for (final line in bullets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text('• $line', style: theme.textTheme.bodySmall),
                ),
            ] else if (release.body.trim().isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(release.body.trim(), style: theme.textTheme.bodySmall),
            ],
            if (release.expectedSha256 != null) ...[
              const SizedBox(height: 6),
              Text(
                'SHA-256: ${release.expectedSha256!.substring(0, 16)}…',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            if (release.apkUrl != null && !isInstalled) ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: isNewer
                    ? FilledButton.icon(
                        onPressed: disabled ? null : onInstall,
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Update Now'),
                      )
                    : OutlinedButton.icon(
                        onPressed: disabled ? null : onInstall,
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: const Text('Install APK'),
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
