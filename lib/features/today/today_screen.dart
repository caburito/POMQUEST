import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/daily_messages.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../pomodoro/providers/pomodoro_providers.dart';
import 'models/today_models.dart';
import 'providers/today_providers.dart';

enum _HomePeriod { week, month }

class TodayScreen extends ConsumerStatefulWidget {
  const TodayScreen({super.key});

  @override
  ConsumerState<TodayScreen> createState() => _TodayScreenState();
}

class _TodayScreenState extends ConsumerState<TodayScreen> {
  bool _introOverlayVisible = false;
  bool _introDismissing = false;
  Timer? _introTimer;
  _HomePeriod _period = _HomePeriod.month;
  late final IntroOverlayActiveNotifier _introNotifier;

  @override
  void initState() {
    super.initState();
    _introNotifier = ref.read(introOverlayActiveProvider.notifier);
    final todayKey = RitualSeenDayNotifier.todayKey();
    final alreadySeen = ref.read(ritualSeenDayProvider) == todayKey;
    final calmMode = ref.read(calmModeProvider);
    if (!alreadySeen && !calmMode) {
      _introOverlayVisible = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _introOverlayVisible) _introNotifier.setActive(true);
      });
      _introTimer = Timer(const Duration(milliseconds: 1550), _dismissIntro);
    }
  }

  @override
  void dispose() {
    _introTimer?.cancel();
    Future.microtask(() => _introNotifier.setActive(false));
    super.dispose();
  }

  void _maybeDisableIntro(UserProfileSummary profile) {
    if (!profile.dailyRitualEnabled && _introOverlayVisible) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _dismissIntro();
      });
    }
  }

  void _dismissIntro() {
    _introTimer?.cancel();
    if (!_introOverlayVisible || _introDismissing) return;
    ref.read(ritualSeenDayProvider.notifier).markSeenToday();
    setState(() => _introDismissing = true);
    Future.delayed(const Duration(milliseconds: 420), () {
      if (mounted) {
        setState(() {
          _introOverlayVisible = false;
          _introDismissing = false;
        });
        _introNotifier.setActive(false);
      }
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(dailyFocusPlanProvider);
    ref.invalidate(userProfileProvider);
    ref.invalidate(jobStatsProvider);
    await ref.read(dailyFocusPlanProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(userProfileProvider);
    final planAsync = ref.watch(dailyFocusPlanProvider);
    final statsAsync = ref.watch(jobStatsProvider);
    final calmMode = ref.watch(calmModeProvider);
    final pomoState = ref.watch(pomodoroControllerProvider).asData?.value;

    final profile = profileAsync.asData?.value;
    if (profile != null) {
      _maybeDisableIntro(profile);
    }

    final now = DateTime.now();
    final dailyMessage = DailyMessages.forDay(now);
    final rawName = profile?.name.trim() ?? '';
    final userName = rawName.isNotEmpty ? rawName.split(' ').first : '';

    return Stack(
      children: [
        Container(
          color: AppColors.editorialBg,
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: planAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (err, _) => ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  const SizedBox(height: 60),
                  Text('Erro ao carregar resumo: $err'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _refresh,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
              data: (plan) => _buildEditorialHome(
                context: context,
                plan: plan,
                profile: profile,
                stats: statsAsync.asData?.value,
                focusToday: pomoState?.completedFocusToday ?? 0,
                userName: userName,
                dailyMessage: dailyMessage,
                calmMode: calmMode,
              ),
            ),
          ),
        ),
        if (_introOverlayVisible)
          Positioned.fill(
            child: _FullScreenCalmHello(
              userName: userName,
              message: dailyMessage,
              dismissing: _introDismissing,
              onSkip: _dismissIntro,
            ),
          ),
      ],
    );
  }

  Widget _buildEditorialHome({
    required BuildContext context,
    required DailyFocusPlan plan,
    required UserProfileSummary? profile,
    required PeriodJobStats? stats,
    required int focusToday,
    required String userName,
    required String dailyMessage,
    required bool calmMode,
  }) {
    final text = Theme.of(context).textTheme;
    final now = DateTime.now();
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final monthPct = ((now.day / daysInMonth) * 100).round().clamp(1, 100);
    final weekPct = ((now.weekday / 7) * 100).round().clamp(1, 100);
    final activePct = _period == _HomePeriod.month ? monthPct : weekPct;

    const emptyCounters = JobCounters(todoCount: 0, doingCount: 0, doneCount: 0);
    final activeCounters = _period == _HomePeriod.month
        ? (stats?.month ?? emptyCounters)
        : (stats?.week ?? emptyCounters);

    final prog = profile?.levelProgress;
    final xpInLevel = prog?.currentInLevel ?? 0;
    final xpToNext = prog?.neededForNext ?? 100;
    final xpRatio = (xpInLevel / xpToNext).clamp(0.0, 1.0);
    final missingXp = (xpToNext - xpInLevel).clamp(0, xpToNext);

    final animDuration = calmMode
        ? Duration.zero
        : const Duration(milliseconds: 460);

    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 100),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: (constraints.maxHeight - 106).clamp(0, 1200),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1) Bloco Off-White Editorial (Topo)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: calmMode ? 1.0 : 0.0, end: 1.0),
                  duration: animDuration,
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Transform.translate(
                    offset: Offset(0, (1 - value) * 24),
                    child: Opacity(opacity: value, child: child),
                  ),
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                    decoration: BoxDecoration(
                      color: AppColors.editorialLight,
                      borderRadius: BorderRadius.circular(34),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Barra superior: Perfil (esq) + Configurações (dir)
                        Row(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                              onTap: () => context.push('/profile'),
                              child: Container(
                                width: 42,
                                height: 42,
                                decoration: BoxDecoration(
                                  color: AppColors.textOnCard,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.person_rounded,
                                  color: AppColors.editorialLight,
                                  size: 21,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Material(
                              color: Colors.white,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => context.push('/settings'),
                                child: const SizedBox(
                                  width: 42,
                                  height: 42,
                                  child: Icon(
                                    Icons.tune_rounded,
                                    color: AppColors.textOnCard,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 36),
                        Text(
                          'Hoje · ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}',
                          style: text.labelLarge?.copyWith(
                            color: AppColors.textOnCard.withValues(alpha: 0.65),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        RichText(
                          text: TextSpan(
                            style: text.displaySmall?.copyWith(
                              color: AppColors.textOnCard,
                              fontWeight: FontWeight.w400,
                              height: 1.12,
                              letterSpacing: -0.6,
                            ),
                            children: [
                              TextSpan(
                                text: userName.isNotEmpty
                                    ? 'Olá, $userName.\n'
                                    : 'Olá.\n',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              TextSpan(text: dailyMessage),
                            ],
                          ),
                        ),
                        const SizedBox(height: 28),
                        // Rodapé do bloco branco: pílulas brancas + botão ↗ para Tarefas
                        Row(
                          children: [
                            Expanded(
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  _WhiteMetricPill(
                                    icon: Icons.bolt_rounded,
                                    iconColor: const Color(0xFFE06D53),
                                    label:
                                        'Urgências: ${plan.topThree.length}',
                                    onTap: () => context.go('/boards'),
                                  ),
                                  _WhiteMetricPill(
                                    icon: Icons.timer_outlined,
                                    iconColor: const Color(0xFFD4941E),
                                    label: 'Focos: $focusToday',
                                    onTap: () => context.push('/stats'),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Material(
                              color: Colors.white,
                              shape: const CircleBorder(),
                              child: InkWell(
                                customBorder: const CircleBorder(),
                                onTap: () => context.go('/boards'),
                                child: const SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Icon(
                                    Icons.north_east_rounded,
                                    color: AppColors.textOnCard,
                                    size: 20,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // 2) Bloco Amarelo Suave — Progresso de XP (compacto, igual referência)
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: calmMode ? 1.0 : 0.0, end: 1.0),
                  duration: calmMode
                      ? Duration.zero
                      : const Duration(milliseconds: 540),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Transform.translate(
                    offset: Offset(0, (1 - value) * 30),
                    child: Opacity(opacity: value, child: child),
                  ),
                  child: Material(
                    color: AppColors.editorialYellow,
                    borderRadius: BorderRadius.circular(28),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push('/profile'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 16,
                        ),
                        child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        'Nível ${profile?.level ?? 1} · ${profile?.xpTotal ?? 0} XP',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: text.titleSmall?.copyWith(
                                          color: AppColors.textOnCard,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      'faltam $missingXp XP',
                                      style: text.labelMedium?.copyWith(
                                        color: AppColors.textOnCard.withValues(
                                          alpha: 0.62,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                  child: LinearProgressIndicator(
                                    value: xpRatio,
                                    minHeight: 7,
                                    backgroundColor: AppColors.textOnCard
                                        .withValues(alpha: 0.14),
                                    color: AppColors.textOnCard,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 14),
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: AppColors.textOnCard.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                            child: const Icon(
                              Icons.shield_outlined,
                              size: 19,
                              color: AppColors.textOnCard,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                ),
                const SizedBox(height: 8),

                // 3) Bloco Azul Suave — Seletor Semana/Mês + Progresso + abre Estatísticas
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: calmMode ? 1.0 : 0.0, end: 1.0),
                  duration: calmMode
                      ? Duration.zero
                      : const Duration(milliseconds: 620),
                  curve: Curves.easeOutCubic,
                  builder: (context, value, child) => Transform.translate(
                    offset: Offset(0, (1 - value) * 36),
                    child: Opacity(opacity: value, child: child),
                  ),
                  child: Material(
                    color: AppColors.editorialBlue,
                    borderRadius: BorderRadius.circular(34),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => context.push(
                        '/stats?period=${_period == _HomePeriod.week ? 'week' : 'month'}',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(22, 18, 22, 22),
                        child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 38,
                                height: 38,
                                decoration: const BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.show_chart_rounded,
                                  size: 19,
                                  color: AppColors.textOnCard,
                                ),
                              ),
                              const Spacer(),
                              Container(
                                padding: const EdgeInsets.all(3),
                                decoration: BoxDecoration(
                                  border: Border.all(
                                    color: AppColors.textOnCard.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    _PeriodPill(
                                      label: 'Semana',
                                      selected: _period == _HomePeriod.week,
                                      onTap: () => setState(
                                        () => _period = _HomePeriod.week,
                                      ),
                                    ),
                                    _PeriodPill(
                                      label: 'Mês',
                                      selected: _period == _HomePeriod.month,
                                      onTap: () => setState(
                                        () => _period = _HomePeriod.month,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 22),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Seu progresso',
                                      style: text.labelLarge?.copyWith(
                                        color: AppColors.textOnCard.withValues(
                                          alpha: 0.72,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      '${activeCounters.doneCount} feitos · ${activeCounters.doingCount} fazendo · ${activeCounters.todoCount} a fazer',
                                      style: text.titleSmall?.copyWith(
                                        color: AppColors.textOnCard,
                                        fontWeight: FontWeight.w700,
                                        height: 1.25,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                '$activePct%',
                                style: text.displayMedium?.copyWith(
                                  color: AppColors.textOnCard,
                                  fontWeight: FontWeight.w400,
                                  height: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _FullScreenCalmHello extends StatelessWidget {
  const _FullScreenCalmHello({
    required this.userName,
    required this.message,
    required this.dismissing,
    required this.onSkip,
  });

  final String userName;
  final String message;
  final bool dismissing;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return AnimatedSlide(
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeInOutCubic,
      offset: dismissing ? const Offset(0, -1.0) : Offset.zero,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 340),
        opacity: dismissing ? 0.0 : 1.0,
        child: Material(
          color: AppColors.editorialLight,
          child: SafeArea(
            child: InkWell(
              onTap: onSkip,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Spacer(),
                    Text(
                      'Um passo de cada vez',
                      style: text.labelLarge?.copyWith(
                        color: AppColors.textOnCard.withValues(alpha: 0.55),
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      userName.isNotEmpty ? 'Olá, $userName' : 'Olá',
                      style: text.displayMedium?.copyWith(
                        color: AppColors.textOnCard,
                        fontWeight: FontWeight.w700,
                        height: 1.08,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      message,
                      style: text.titleLarge?.copyWith(
                        color: AppColors.textOnCard.withValues(alpha: 0.78),
                        height: 1.35,
                      ),
                    ),
                    const Spacer(),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: onSkip,
                        child: Text(
                          'Pular',
                          style: text.labelLarge?.copyWith(
                            color: AppColors.textOnCard.withValues(alpha: 0.55),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WhiteMetricPill extends StatelessWidget {
  const _WhiteMetricPill({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  color: AppColors.textOnCard,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PeriodPill extends StatelessWidget {
  const _PeriodPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.textOnCard : Colors.transparent,
      borderRadius: BorderRadius.circular(AppRadii.pill),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppColors.textOnCard,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}
