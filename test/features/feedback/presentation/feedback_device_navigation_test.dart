import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:washroom_ops/app/router/app_router.dart';
import 'package:washroom_ops/features/auth/data/session_controller.dart';
import 'package:washroom_ops/features/auth/domain/user_session.dart';
import 'package:washroom_ops/features/auth/presentation/login_page.dart';
import 'package:washroom_ops/features/feedback/data/feedback_repository.dart';
import 'package:washroom_ops/features/feedback/domain/feedback_models.dart';
import 'package:washroom_ops/features/feedback/presentation/feedback_device_page.dart';
import 'package:washroom_ops/features/feedback/presentation/widgets/feedback_admin_exit_control.dart';
import 'package:washroom_ops/features/feedback/presentation/widgets/feedback_choice_panel.dart';
import 'package:washroom_ops/features/feedback/presentation/widgets/feedback_welcome_cta.dart';
import 'package:washroom_ops/l10n/app_localizations_context.dart';
import 'package:washroom_ops/l10n/generated/app_localizations.dart';

void main() {
  testWidgets(
    'system Back keeps the feedback route and its current step open',
    (tester) async {
      await _openFeedback(tester);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(FeedbackWelcomeCta), findsOneWidget);

      await tester.tap(find.byType(FeedbackWelcomeCta));
      await tester.pumpAndSettle();
      expect(find.byType(FeedbackChoicePanel), findsOneWidget);

      expect(await tester.binding.handlePopRoute(), isTrue);
      await tester.pumpAndSettle();
      expect(find.byType(FeedbackChoicePanel), findsOneWidget);

      await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
      await tester.pumpAndSettle();
      expect(find.byType(FeedbackWelcomeCta), findsOneWidget);
    },
  );

  testWidgets('admin sign-out can still leave feedback mode', (tester) async {
    await _openFeedback(tester);

    await tester.tap(find.byType(FeedbackAdminExitControl));
    await tester.pumpAndSettle();
    final dialog = find.byType(Dialog);
    final l10n = AppLocalizations.of(tester.element(dialog));
    await tester.tap(find.text(l10n.feedbackAdminExitButton));
    await tester.pumpAndSettle();

    expect(find.byType(FeedbackDevicePage), findsNothing);
    expect(find.byType(LoginPage), findsOneWidget);
  });
}

Future<void> _openFeedback(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sessionControllerProvider.overrideWith(_FeedbackSessionController.new),
        feedbackDeviceStateProvider.overrideWith(
          (_) async => FeedbackDeviceState(
            washroom: null,
            metrics: FeedbackMetrics.empty(),
            reasons: const [],
          ),
        ),
      ],
      child: Consumer(
        builder: (context, ref, child) => MaterialApp.router(
          routerConfig: ref.watch(appRouterProvider),
          localizationsDelegates: appLocalizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  expect(find.byType(FeedbackDevicePage), findsOneWidget);
}

class _FeedbackSessionController extends SessionController {
  @override
  SessionState build() => const SessionState.authenticated(
    UserSession(
      userId: 'feedback-device',
      tenantId: 'tenant',
      airportId: 'airport',
      username: 'feedback-device',
      role: 'feedback_device',
      email: '',
      lastLogin: null,
      washroomIds: [],
      authToken: '',
      refreshToken: '',
    ),
  );

  @override
  Future<void> signOut() async {
    state = const SessionState.unauthenticated();
  }
}
