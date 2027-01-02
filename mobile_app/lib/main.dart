import 'dart:async';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/config.dart';
import 'core/push_service.dart';
import 'core/updater.dart';
import 'features/auth/auth_screen.dart';
import 'features/auth/auth_service.dart';
import 'features/auth/pattern_lock_screen.dart';
import 'features/doctor/doctor_home_tab.dart';
import 'features/doctor/doctor_reports_tab.dart';
import 'features/patient/ai_chat_tab.dart';
import 'features/patient/doctors_tab.dart';
import 'features/patient/patient_home_tab.dart';
import 'features/patient/reports_tab.dart';
import 'features/shared/profile_tab.dart';
import 'features/shared/updates_tab.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final hasSupabaseKey = AppConfig.supabaseAnonKey.isNotEmpty;
  if (hasSupabaseKey) {
    await Supabase.initialize(
      url: AppConfig.supabaseUrl,
      anonKey: AppConfig.supabaseAnonKey,
    );
  }
  await PushService.init();

  runApp(IasoMedApp(authEnabled: hasSupabaseKey));
}

class IasoMedApp extends StatelessWidget {
  final bool authEnabled;

  const IasoMedApp({super.key, this.authEnabled = false});

  // Option A: Calm Clinical Teal theme (shared across light & dark modes)
  static const _brandTeal = Color(0xFF0D9488);
  static const _brandSky = Color(0xFF0EA5E9);

  ThemeData _buildTheme(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final baseScheme = ColorScheme.fromSeed(
      seedColor: _brandTeal,
      brightness: brightness,
    );
    final colorScheme = baseScheme.copyWith(
      primary: isDark ? const Color(0xFF2DD4BF) : _brandTeal,
      secondary: isDark ? const Color(0xFF38BDF8) : _brandSky,
      surface: isDark ? const Color(0xFF0B1416) : const Color(0xFFF4FAFA),
      surfaceContainerLow: isDark ? const Color(0xFF111F22) : Colors.white,
      surfaceContainer: isDark ? const Color(0xFF142529) : const Color(0xFFEAF5F4),
      outlineVariant: isDark ? const Color(0xFF1E3538) : const Color(0xFFD5E9E7),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surface,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colorScheme.outlineVariant, width: 1),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 68,
        backgroundColor: colorScheme.surfaceContainerLow,
        elevation: 0,
        indicatorColor: colorScheme.primary.withValues(alpha: isDark ? 0.22 : 0.14),
        indicatorShape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
            color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
          );
        }),
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 24,
            color: selected ? colorScheme.primary : colorScheme.onSurfaceVariant,
          );
        }),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerLow,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.5),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IASO Med',
      debugShowCheckedModeBanner: false,
      theme: _buildTheme(Brightness.light),
      darkTheme: _buildTheme(Brightness.dark),
      home: authEnabled ? const AuthGate() : const AppShell(),
    );
  }
}

/// Switches cleanly between AuthScreen, 3x3 PatternLockScreen, and AppShell.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _authService = AuthService();
  StreamSubscription<AuthState>? _sub;

  User? _user;
  String _name = 'User';
  String _role = 'patient';
  bool _patternEnabled = false;
  bool _patternLocked = false;
  bool _booting = true;

  @override
  void initState() {
    super.initState();
    _syncUser(_authService.currentUser);
    _sub = Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.tokenRefreshed) return;
      _syncUser(data.session?.user);
    });
  }

  Future<void> _syncUser(User? user) async {
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _user = null;
        _patternEnabled = false;
        _patternLocked = false;
        _booting = false;
      });
      return;
    }

    final results = await Future.wait([
      _authService.loadProfile(user),
      _authService.isPatternLockEnabled(),
    ]);
    final profile = results[0] as Map<String, String>;
    final hasPattern = results[1] as bool;

    if (!mounted) return;
    setState(() {
      _user = user;
      _name = profile['name'] ?? 'User';
      _role = profile['role'] ?? 'patient';
      _patternEnabled = hasPattern;
      _patternLocked = hasPattern;
      _booting = false;
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_booting) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_user == null) {
      return AuthScreen(authService: _authService);
    }
    if (_patternEnabled && _patternLocked) {
      return PatternLockScreen(
        userName: _name,
        onVerify: (nodes) => _authService.verifyPattern(_user!.id, nodes),
        onUnlocked: () => setState(() => _patternLocked = false),
        onSignOut: _authService.signOut,
      );
    }
    return AppShell(
      userId: _user!.id,
      userName: _name,
      userEmail: _user!.email ?? '',
      userRole: _role,
      patternEnabled: _patternEnabled,
      onLockNow: _patternEnabled ? () => setState(() => _patternLocked = true) : null,
      onSignOut: _authService.signOut,
      onDeleteAccount: _authService.deleteOwnAccount,
    );
  }
}

/// Clean 4-tab bottom navigation shell for core workflows:
/// Patient: Home | Reports | AI Chat | Doctors
/// Doctor:  Home | Review  | AI Chat | Schedule
/// App Updates lives inside Profile & Security (with badge dot when available).
class AppShell extends StatefulWidget {
  final String? userId;
  final String userName;
  final String userEmail;
  final String userRole;
  final bool patternEnabled;
  final bool playStoreBuild;
  final VoidCallback? onLockNow;
  final VoidCallback? onSignOut;
  final Future<void> Function()? onDeleteAccount;

  const AppShell({
    super.key,
    this.userId,
    this.userName = 'Guest Preview',
    this.userEmail = '',
    this.userRole = 'patient',
    this.patternEnabled = false,
    this.playStoreBuild = AppConfig.playStoreBuild,
    this.onLockNow,
    this.onSignOut,
    this.onDeleteAccount,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  AppReleaseInfo? _availableUpdate;

  @override
  void initState() {
    super.initState();
    if (!widget.playStoreBuild) {
      _checkForUpdatesSilently();
    }
  }

  Future<void> _checkForUpdatesSilently() async {
    if (widget.playStoreBuild) return;
    try {
      final info = await PackageInfo.fromPlatform();
      final releases = await AppUpdater(playStoreBuild: widget.playStoreBuild)
          .fetchReleases(limit: 5);
      if (releases.isEmpty) return;
      final latest = releases.first;
      if (compareVersions(latest.tagName, info.version) > 0 && mounted) {
        setState(() => _availableUpdate = latest);
      }
    } catch (_) {
      // Silent background check; ignore offline/platform errors.
    }
  }

  void _openUpdatesPage() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          appBar: AppBar(title: const Text('App Updates')),
          body: UpdatesTab(
            playStoreBuild: widget.playStoreBuild,
            onUpdateFound: (update) {
              if (mounted) setState(() => _availableUpdate = update);
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDoctor = widget.userRole == 'doctor';
    final titles = [
      'IASO Med',
      isDoctor ? 'Shared Reports' : 'Reports',
      'AI Health Chat',
      isDoctor ? 'Schedule & Visits' : 'Doctors & Visits',
    ];

    final pages = [
      isDoctor
          ? DoctorHomeTab(
              userName: widget.userName,
              userId: widget.userId,
              onOpenReview: () => setState(() => _selectedIndex = 1),
              onOpenMessages: () => setState(() => _selectedIndex = 3),
            )
          : PatientHomeTab(
              userName: widget.userName,
              userId: widget.userId,
              onOpenReports: () => setState(() => _selectedIndex = 1),
              onOpenChat: () => setState(() => _selectedIndex = 2),
              onOpenDoctors: () => setState(() => _selectedIndex = 3),
            ),
      isDoctor
          ? DoctorReportsTab(userId: widget.userId)
          : ReportsTab(userId: widget.userId),
      const AiChatTab(),
      DoctorsTab(
        userId: widget.userId,
        userRole: widget.userRole,
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                titles[_selectedIndex],
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (_selectedIndex == 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.28),
                  ),
                ),
                child: Text(
                  isDoctor ? 'Doctor' : 'Patient',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Profile & Security',
            icon: Badge(
              isLabelVisible: !widget.playStoreBuild && _availableUpdate != null,
              smallSize: 8,
              backgroundColor: theme.colorScheme.error,
              child: const Icon(Icons.person_outline_rounded),
            ),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                showDragHandle: true,
                builder: (_) => ProfileSheet(
                  name: widget.userName,
                  email: widget.userEmail,
                  role: widget.userRole,
                  patternEnabled: widget.patternEnabled,
                  playStoreBuild: widget.playStoreBuild,
                  onLockNow: widget.onLockNow,
                  onOpenUpdates: widget.playStoreBuild ? null : _openUpdatesPage,
                  onSignOut: widget.onSignOut,
                  onDeleteAccount: widget.userId == null
                      ? null
                      : (widget.onDeleteAccount ?? AuthService().deleteOwnAccount),
                ),
              );
            },
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          if (!widget.playStoreBuild && _availableUpdate != null)
            MaterialBanner(
              content: Text(
                'Update ${_availableUpdate!.tagName} available (${_availableUpdate!.formattedSize})',
                softWrap: true,
              ),
              leading: Icon(Icons.system_update, color: theme.colorScheme.primary),
              backgroundColor: theme.colorScheme.surfaceContainer,
              actions: [
                TextButton(
                  onPressed: _openUpdatesPage,
                  child: const Text('VIEW UPDATE'),
                ),
              ],
            ),
          Expanded(
            child: IndexedStack(
              index: _selectedIndex,
              children: pages,
            ),
          ),
        ],
      ),
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: theme.colorScheme.outlineVariant, width: 1),
          ),
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex,
          onDestinationSelected: (idx) => setState(() => _selectedIndex = idx),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
            ),
            NavigationDestination(
              icon: const Icon(Icons.description_outlined),
              selectedIcon: const Icon(Icons.description_rounded),
              label: isDoctor ? 'Review' : 'Reports',
            ),
            NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined, color: theme.colorScheme.secondary),
              selectedIcon: Icon(Icons.auto_awesome_rounded, color: theme.colorScheme.secondary),
              label: 'AI Chat',
            ),
            NavigationDestination(
              icon: const Icon(Icons.medical_services_outlined),
              selectedIcon: const Icon(Icons.medical_services_rounded),
              label: isDoctor ? 'Schedule' : 'Doctors',
            ),
          ],
        ),
      ),
    );
  }
}
