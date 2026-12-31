import 'dart:async';
import 'package:flutter/material.dart';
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

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'IASO Med',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0EA5E9),
        brightness: Brightness.light,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF0EA5E9),
        brightness: Brightness.dark,
      ),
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
    );
  }
}

/// Separate bottom navigation tab for every core feature:
/// Patient: Home | Reports | AI Chat | Doctors | Updates
/// Doctor:  Home | Shared Reports | AI Chat | Schedule | Updates
class AppShell extends StatefulWidget {
  final String? userId;
  final String userName;
  final String userEmail;
  final String userRole;
  final bool patternEnabled;
  final VoidCallback? onLockNow;
  final VoidCallback? onSignOut;

  const AppShell({
    super.key,
    this.userId,
    this.userName = 'Guest Preview',
    this.userEmail = '',
    this.userRole = 'patient',
    this.patternEnabled = false,
    this.onLockNow,
    this.onSignOut,
  });

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  AppReleaseInfo? _availableUpdate;

  @override
  Widget build(BuildContext context) {
    final isDoctor = widget.userRole == 'doctor';
    final titles = [
      'IASO Med',
      isDoctor ? 'Shared Reports' : 'Reports',
      'AI Health Chat',
      isDoctor ? 'Schedule & Visits' : 'Doctors & Visits',
      'App Updates',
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
      UpdatesTab(
        onUpdateFound: (update) {
          if (mounted) setState(() => _availableUpdate = update);
        },
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(titles[_selectedIndex]),
        actions: [
          IconButton(
            tooltip: 'Profile & Security',
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () {
              showModalBottomSheet<void>(
                context: context,
                builder: (_) => ProfileSheet(
                  name: widget.userName,
                  email: widget.userEmail,
                  role: widget.userRole,
                  patternEnabled: widget.patternEnabled,
                  onLockNow: widget.onLockNow,
                  onOpenUpdates: () => setState(() => _selectedIndex = 4),
                  onSignOut: widget.onSignOut,
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          if (_availableUpdate != null && _selectedIndex != 4)
            MaterialBanner(
              content: Text(
                'Update ${_availableUpdate!.tagName} available (${_availableUpdate!.formattedSize})',
              ),
              leading: const Icon(Icons.system_update),
              actions: [
                TextButton(
                  onPressed: () => setState(() => _selectedIndex = 4),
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
      bottomNavigationBar: NavigationBar(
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
          const NavigationDestination(
            icon: Icon(Icons.smart_toy_outlined),
            selectedIcon: Icon(Icons.smart_toy_rounded),
            label: 'AI Chat',
          ),
          NavigationDestination(
            icon: const Icon(Icons.medical_services_outlined),
            selectedIcon: const Icon(Icons.medical_services_rounded),
            label: isDoctor ? 'Schedule' : 'Doctors',
          ),
          const NavigationDestination(
            icon: Icon(Icons.system_update_outlined),
            selectedIcon: Icon(Icons.system_update_rounded),
            label: 'Updates',
          ),
        ],
      ),
    );
  }
}
