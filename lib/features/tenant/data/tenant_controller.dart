import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/environment_config.dart';
import '../domain/tenant_models.dart';
import 'tenant_repository.dart';

final tenantControllerProvider =
    NotifierProvider<TenantController, TenantState>(TenantController.new);

final activeTenantProvider = Provider<TenantContext?>(
  (ref) => ref.watch(tenantControllerProvider).context,
);

class TenantController extends Notifier<TenantState> {
  @override
  TenantState build() => TenantState.initial();

  Future<void> restoreCachedBranding() async {
    await _restoreCachedPresentation(null);
    if (!ref.mounted || state.context != null) return;

    final repository = ref.read(tenantRepositoryProvider);
    final tenantSlug = ref.read(environmentConfigProvider).tenantSlug.trim();
    if (tenantSlug.isEmpty) return;

    try {
      final branding = await repository.fetchBrandingBySlug(tenantSlug);
      if (ref.mounted && state.context == null) {
        state = state.copyWith(branding: branding);
        await repository.cacheBranding(branding);
      }
    } catch (_) {
      // Cached/default branding is already available; login should not depend on branding.
    }
  }

  Future<void> setContext(TenantContext context) async {
    state = state.copyWith(context: context, isLoading: true);
    await _restoreCachedPresentation(context);
    if (!ref.mounted || !identical(state.context, context)) return;
    try {
      final tenantSettings = await ref
          .read(tenantRepositoryProvider)
          .fetchTenantSettings(context);
      if (!ref.mounted || !identical(state.context, context)) return;
      state = state.copyWith(
        branding: tenantSettings.branding,
        dateTimeSettings: tenantSettings.dateTimeSettings,
        isLoading: false,
      );
    } catch (_) {
      if (ref.mounted && identical(state.context, context)) {
        state = state.copyWith(isLoading: false);
      }
    }
  }

  Future<void> _restoreCachedPresentation(TenantContext? context) async {
    try {
      final repository = ref.read(tenantRepositoryProvider);
      final cached = await repository.readCachedBranding();
      final dateTimeSettings = await repository.readCachedDateTimeSettings();
      if (ref.mounted && identical(state.context, context)) {
        state = state.copyWith(
          branding: cached,
          dateTimeSettings: dateTimeSettings,
        );
      }
    } catch (_) {
      // Defaults or the current tenant presentation can be used.
    }
  }

  void clear() => state = TenantState.initial();
}
