import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:washroom_ops/app/app.dart';
import 'package:washroom_ops/core/config/environment_config.dart';
import 'package:washroom_ops/core/date/date_time.dart';
import 'package:washroom_ops/core/network/dio_provider.dart';
import 'package:washroom_ops/core/storage/secure_storage.dart';
import 'package:washroom_ops/core/storage/session_keys.dart';
import 'package:washroom_ops/features/auth/data/auth_repository.dart';
import 'package:washroom_ops/features/auth/presentation/login_page.dart';
import 'package:washroom_ops/shared/widgets/app_loading_dialog.dart';

void main() {
  setUpAll(initializeAppDateAndTime);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('sign-in opens while public branding is still pending', (
    tester,
  ) async {
    final pendingBranding = Completer<void>();
    final container = _startupContainer(_SavedSession());
    addTearDown(container.dispose);
    var brandingRequested = false;
    container
        .read(dioProvider)
        .interceptors
        .add(
          InterceptorsWrapper(
            onRequest: (options, handler) async {
              expect(options.path, '/tenants/branding/mial');
              brandingRequested = true;
              await pendingBranding.future;
              handler.resolve(
                Response(requestOptions: options, data: <String, Object?>{}),
              );
            },
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const WashroomOpsApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(brandingRequested, isTrue);
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(AppLoadingDialog), findsNothing);
    pendingBranding.complete();
    await tester.pumpAndSettle();
  });

  testWidgets('an unresponsive saved session falls back to sign-in', (
    tester,
  ) async {
    final pendingToken = Completer<String?>();
    final storage = _SavedSession(pendingToken.future);
    final container = _startupContainer(storage);
    addTearDown(container.dispose);
    var otpRequested = false;
    container
        .read(dioProvider)
        .interceptors
        .add(
          InterceptorsWrapper(
            onRequest: (options, handler) {
              if (options.path == '/auth/request-otp') {
                otpRequested = true;
                handler.resolve(Response<void>(requestOptions: options));
              } else {
                expect(options.path, '/tenants/branding/mial');
                handler.resolve(
                  Response(requestOptions: options, data: <String, Object?>{}),
                );
              }
            },
          ),
        );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const WashroomOpsApp(),
      ),
    );
    expect(find.byType(AppLoadingDialog), findsOneWidget);

    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
    expect(find.byType(AppLoadingDialog), findsNothing);

    final otp = container.read(authRepositoryProvider).requestOtp('test');
    await tester.pumpAndSettle();
    expect(otpRequested, isTrue);
    expect(storage.tokenReads, 1);
    await otp;

    pendingToken.complete('saved-token');
    await tester.pumpAndSettle();
    expect(find.byType(LoginPage), findsOneWidget);
  });
}

ProviderContainer _startupContainer(SecureStorageService storage) {
  return ProviderContainer(
    overrides: [
      secureStorageProvider.overrideWithValue(storage),
      environmentConfigProvider.overrideWithValue(
        const EnvironmentConfig(
          flavor: AppFlavor.prod,
          apiBaseUrl: 'https://example.test',
          portalBaseUrl: '',
          feedbackWebUrl: '',
          feedbackVideoUrl: '',
          tenantSlug: 'mial',
          oneSignalAppId: '',
          enableNetworkLogging: false,
        ),
      ),
    ],
  );
}

class _SavedSession extends SecureStorageService {
  _SavedSession([this.pendingToken]);

  final Future<String?>? pendingToken;
  var tokenReads = 0;

  @override
  Future<String?> read(String key) async {
    if (key == SessionKeys.authToken) {
      tokenReads++;
      return pendingToken;
    }
    if (key == SessionKeys.washroomIds) return '[]';
    return pendingToken == null ? null : 'saved-value';
  }
}
