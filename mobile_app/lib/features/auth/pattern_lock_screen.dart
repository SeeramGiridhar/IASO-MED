import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import '../../core/pattern_lock.dart';

/// Clean 3x3 tap/drag Pattern Lock gate matching Web `src/lib/patternLock.ts`.
/// Automatically inserts skipped middle nodes across rows, columns, and diagonals.
class PatternLockScreen extends StatefulWidget {
  final String userName;
  final Future<bool> Function(List<int> nodes) onVerify;
  final VoidCallback onUnlocked;
  final VoidCallback onSignOut;

  const PatternLockScreen({
    super.key,
    required this.userName,
    required this.onVerify,
    required this.onUnlocked,
    required this.onSignOut,
  });

  @override
  State<PatternLockScreen> createState() => _PatternLockScreenState();
}

class _PatternLockScreenState extends State<PatternLockScreen> {
  final List<int> _selectedNodes = [];
  final LocalAuthentication _localAuth = LocalAuthentication();
  bool _verifying = false;
  bool _biometricAvailable = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkBiometric();
  }

  Future<void> _checkBiometric() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      final canCheck = await _localAuth.canCheckBiometrics;
      if (mounted) {
        setState(() => _biometricAvailable = supported && canCheck);
      }
    } catch (_) {
      // Ignore safely on platforms/tests without biometric hardware
    }
  }

  Future<void> _unlockWithBiometric() async {
    setState(() {
      _verifying = true;
      _error = null;
    });
    try {
      final authenticated = await _localAuth.authenticate(
        localizedReason: 'Unlock IASO Med to view your medical reports',
        options: const AuthenticationOptions(biometricOnly: true, stickyAuth: true),
      );
      if (!mounted) return;
      if (authenticated) {
        widget.onUnlocked();
        return;
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Biometric unlock unavailable. Use your pattern.');
      }
    } finally {
      if (mounted) setState(() => _verifying = false);
    }
  }

  void _addNode(int node) {
    if (_verifying || _selectedNodes.contains(node)) return;
    setState(() {
      _error = null;
      if (_selectedNodes.isNotEmpty) {
        final mid = getIntermediateNode(_selectedNodes.last, node);
        if (mid != null && !_selectedNodes.contains(mid)) {
          _selectedNodes.add(mid);
        }
      }
      _selectedNodes.add(node);
    });
  }

  void _clear() {
    setState(() {
      _selectedNodes.clear();
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_selectedNodes.length < minPatternNodes) {
      setState(() => _error = 'Select at least $minPatternNodes dots.');
      return;
    }

    setState(() {
      _verifying = true;
      _error = null;
    });

    final ok = await widget.onVerify(List<int>.from(_selectedNodes));
    if (!mounted) return;

    if (ok) {
      widget.onUnlocked();
    } else {
      setState(() {
        _verifying = false;
        _selectedNodes.clear();
        _error = 'Incorrect pattern. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline_rounded, size: 48, color: theme.colorScheme.primary),
                const SizedBox(height: 12),
                Text(
                  'Unlock IASO Med',
                  style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Text(
                  'Hi ${widget.userName}, enter your 3×3 security pattern.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: 260,
                  height: 260,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 16,
                      mainAxisSpacing: 16,
                    ),
                    itemCount: 9,
                    itemBuilder: (context, index) {
                      final order = _selectedNodes.indexOf(index);
                      final selected = order != -1;
                      return InkWell(
                        borderRadius: BorderRadius.circular(40),
                        onTap: () => _addNode(index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 120),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.surfaceContainerHighest,
                            border: Border.all(
                              color: selected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.outlineVariant,
                              width: 2,
                            ),
                          ),
                          child: Center(
                            child: selected
                                ? Text(
                                    '${order + 1}',
                                    style: TextStyle(
                                      color: theme.colorScheme.onPrimary,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 18,
                                    ),
                                  )
                                : Container(
                                    width: 12,
                                    height: 12,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                ],
                const SizedBox(height: 20),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 8,
                  children: [
                    OutlinedButton(
                      onPressed: _verifying ? null : _clear,
                      child: const Text('Clear'),
                    ),
                    FilledButton(
                      onPressed: _verifying ? null : _submit,
                      child: _verifying
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Unlock'),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (_biometricAvailable)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: OutlinedButton.icon(
                      onPressed: _verifying ? null : _unlockWithBiometric,
                      icon: const Icon(Icons.fingerprint_rounded),
                      label: const Text(
                        'Unlock with Fingerprint / Face',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                TextButton(
                  onPressed: _verifying ? null : widget.onSignOut,
                  child: const Text('Sign out instead'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
