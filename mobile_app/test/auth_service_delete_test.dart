import 'package:flutter_test/flutter_test.dart';
import 'package:iaso_med_mobile/core/config.dart';
import 'package:iaso_med_mobile/features/auth/auth_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

User _fakeUser({String id = 'user-123'}) {
  return User(
    id: id,
    appMetadata: const {},
    userMetadata: const {'full_name': 'Test User', 'role': 'patient'},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  );
}

void main() {
  group('AuthService.deleteOwnAccount', () {
    test('throws StateError when no user is signed in', () async {
      var rpcCalled = false;
      final auth = AuthService(
        currentUserProvider: () => null,
        rpcCaller: (_, {params}) async {
          rpcCalled = true;
          return null;
        },
      );

      await expectLater(auth.deleteOwnAccount(), throwsStateError);
      expect(rpcCalled, isFalse);
    });

    test('runs storage cleanup -> delete_own_account RPC -> cache cleanup -> global signOut in order', () async {
      final steps = <String>[];

      final auth = AuthService(
        currentUserProvider: () => _fakeUser(id: 'patient-42'),
        storageCleaner: (uid) async => steps.add('storage:$uid'),
        rpcCaller: (fn, {params}) async {
          steps.add('rpc:$fn');
          return null;
        },
        cacheCleaner: () async => steps.add('cache'),
        signOutFn: ({scope = SignOutScope.global}) async =>
            steps.add('signOut:${scope.name}'),
      );

      await auth.deleteOwnAccount();

      expect(steps, [
        'storage:patient-42',
        'rpc:delete_own_account',
        'cache',
        'signOut:global',
      ]);
    });

    test('falls back to SignOutScope.local when global signOut throws', () async {
      final scopesAttempted = <SignOutScope>[];

      final auth = AuthService(
        currentUserProvider: () => _fakeUser(),
        storageCleaner: (_) async => throw Exception('storage offline'),
        rpcCaller: (_, {params}) async => null,
        cacheCleaner: () async => throw Exception('cache missing'),
        signOutFn: ({scope = SignOutScope.global}) async {
          scopesAttempted.add(scope);
          if (scope == SignOutScope.global) {
            throw const AuthException('JWT invalidated');
          }
        },
      );

      await auth.deleteOwnAccount();

      expect(scopesAttempted, [SignOutScope.global, SignOutScope.local]);
    });

    test('throws friendly support message when RPC fails and skips cache/signOut', () async {
      var cacheCleared = false;
      var signedOut = false;

      final auth = AuthService(
        currentUserProvider: () => _fakeUser(),
        storageCleaner: (_) async {},
        rpcCaller: (_, {params}) async =>
            throw const PostgrestException(message: 'function delete_own_account does not exist'),
        cacheCleaner: () async => cacheCleared = true,
        signOutFn: ({scope = SignOutScope.global}) async => signedOut = true,
      );

      await expectLater(
        auth.deleteOwnAccount(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            allOf(
              contains(AppConfig.supportEmail),
              contains(AppConfig.privacyPolicyUrl),
            ),
          ),
        ),
      );
      expect(cacheCleared, isFalse);
      expect(signedOut, isFalse);
    });

    test('surfaces admin restriction message when RPC blocks admin self-deletion', () async {
      var signedOut = false;

      final auth = AuthService(
        currentUserProvider: () => _fakeUser(),
        storageCleaner: (_) async {},
        rpcCaller: (_, {params}) async =>
            throw const PostgrestException(message: 'Admin accounts cannot be self-deleted'),
        cacheCleaner: () async {},
        signOutFn: ({scope = SignOutScope.global}) async => signedOut = true,
      );

      await expectLater(
        auth.deleteOwnAccount(),
        throwsA(
          isA<Exception>().having(
            (e) => e.toString(),
            'message',
            allOf(
              contains('Admin accounts cannot be self-deleted'),
              contains(AppConfig.supportEmail),
              contains(AppConfig.privacyPolicyUrl),
            ),
          ),
        ),
      );
      expect(signedOut, isFalse);
    });
  });
}
