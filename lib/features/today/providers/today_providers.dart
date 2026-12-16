import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/config/supabase_provider.dart';
import '../../boards/providers/boards_providers.dart';
import '../../reminders/deadline_reminder_service.dart';
import '../data/today_repository.dart';
import '../domain/daily_focus_selector.dart';
import '../models/today_models.dart';

final inMemoryTodayRepoProvider = Provider<InMemoryTodayRepository>((ref) {
  return InMemoryTodayRepository(ref.watch(inMemoryBoardsRepoProvider));
});

final todayRepositoryProvider = Provider<TodayRepository>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final session = ref.watch(currentSessionProvider);
  final isPreview = ref.watch(previewModeProvider);

  if (client != null && session != null && !isPreview) {
    return SupabaseTodayRepository(client);
  }
  return ref.watch(inMemoryTodayRepoProvider);
});

final userProfileProvider = FutureProvider<UserProfileSummary>((ref) async {
  return ref.watch(todayRepositoryProvider).loadProfile();
});

final xpHistoryProvider = FutureProvider<List<XpEventEntry>>((ref) async {
  return ref.watch(todayRepositoryProvider).loadRecentXpEvents();
});

final jobStatsProvider = FutureProvider<PeriodJobStats>((ref) async {
  // Recomputa sempre que o plano do dia muda
  ref.watch(dailyFocusPlanProvider);
  return ref.watch(todayRepositoryProvider).loadJobStats();
});

/// Modo calmo (baixa estimulação sensorial): desativa animações líquidas e tremor do boss.
final calmModeProvider = NotifierProvider<CalmModeNotifier, bool>(
  CalmModeNotifier.new,
);

class CalmModeNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setEnabled(bool enabled) => state = enabled;
}

/// Verdadeiro enquanto a tela calma inicial ("Olá") está ocupando 100% da tela,
/// ocultando menus e o FAB do Pomodoro no AppShell.
final introOverlayActiveProvider =
    NotifierProvider<IntroOverlayActiveNotifier, bool>(
      IntroOverlayActiveNotifier.new,
    );

class IntroOverlayActiveNotifier extends Notifier<bool> {
  @override
  bool build() => false;

  void setActive(bool active) {
    if (!ref.mounted) return;
    if (state != active) state = active;
  }
}

final dailyFocusPlanProvider = FutureProvider<DailyFocusPlan>((ref) async {
  final repo = ref.watch(todayRepositoryProvider);
  final client = ref.watch(supabaseClientProvider);
  final session = ref.watch(currentSessionProvider);
  final isPreview = ref.watch(previewModeProvider);

  if (client != null && session != null && !isPreview) {
    final channel = client.channel('today-focus-feed')
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'cards',
        callback: (_) => ref.invalidateSelf(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'checklist_items',
        callback: (_) => ref.invalidateSelf(),
      )
      ..onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: 'daily_focus',
        callback: (_) => ref.invalidateSelf(),
      )
      ..subscribe();

    ref.onDispose(() {
      client.removeChannel(channel);
    });
  }

  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final candidates = await repo.loadCandidates();
  final saved = await repo.loadSavedFocus(today);
  final profile = await repo.loadProfile();

  // Agenda/atualiza lembretes locais antes do horário de entrega (no-op na Web)
  unawaited(
    DeadlineReminderService.syncReminders(
      items: candidates,
      minutesBefore: profile.deadlineReminderMin,
    ),
  );

  return buildDailyFocusPlan(
    candidates: candidates,
    today: today,
    currentUserId: repo.currentUserId,
    savedFocus: saved,
  );
});

/// Controla se o ritual "Um passo de cada vez" já foi concluído/pulado no dia atual.
final ritualSeenDayProvider = NotifierProvider<RitualSeenDayNotifier, String?>(
  RitualSeenDayNotifier.new,
);

class RitualSeenDayNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  static String todayKey([DateTime? now]) {
    final d = now ?? DateTime.now();
    return '${d.year}-${d.month}-${d.day}';
  }

  void markSeenToday() => state = todayKey();
  void replayRitual() => state = null;
}
