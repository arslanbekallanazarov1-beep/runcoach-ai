import 'package:flutter/material.dart';

import '../l10n/app_strings.dart';
import '../models/auth_user.dart';
import '../models/friend_activity.dart';
import '../models/workout_history.dart';
import '../services/friend_service.dart';
import '../services/workout_history_service.dart';
import '../widgets/app_surface_card.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    required this.languageCode,
    required this.workoutHistory,
    this.friendService,
    this.user,
    this.onRecordRun,
    super.key,
  });

  final String languageCode;
  final WorkoutHistoryService workoutHistory;
  final FriendService? friendService;
  final AuthUser? user;
  final VoidCallback? onRecordRun;

  static FriendService? _defaultFriendService;
  FriendService get _activeFriendService =>
      friendService ?? (_defaultFriendService ??= FriendService());

  double get _thisWeekDistanceKm {
    final now = DateTime.now();
    final monday = now.subtract(Duration(days: now.weekday - 1));
    final startOfWeek = DateTime(monday.year, monday.month, monday.day);
    return workoutHistory.workouts
        .where((w) => w.date.isAfter(startOfWeek.subtract(const Duration(seconds: 1))))
        .fold(0.0, (sum, w) => sum + w.distanceKm);
  }

  String _formatPace(double pace) {
    if (pace <= 0) return '--';
    final minutes = pace.floor();
    final seconds = ((pace - minutes) * 60).round();
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }

  String _weatherEmoji(double t) {
    if (t < 0) return '🥶';
    if (t < 10) return '🧥';
    if (t < 18) return '🌤';
    if (t < 25) return '☀️';
    return '🔥';
  }

  String _clothingAdvice(double t, bool ru) {
    if (t < 5) return ru ? 'Тёплая куртка, перчатки и шапка.' : 'Warm jacket, gloves, hat.';
    if (t < 15) return ru ? 'Лёгкая куртка или лонгслив.' : 'Light jacket or long sleeve.';
    if (t < 22) return ru ? 'Футболка и шорты — идеально!' : 'T-shirt and shorts — perfect!';
    return ru ? 'Лёгкая одежда, пейте воду.' : 'Light clothing, stay hydrated.';
  }

  String? _todayPlan(int wd, bool ru) {
    switch (wd) {
      case 1: return ru ? '🟢 Лёгкий бег 40 мин' : '🟢 Easy run 40 min';
      case 2: return ru ? '🔵 Интервалы 6x400 м' : '🔵 Intervals 6x400 m';
      case 3: return ru ? '😴 Отдых и растяжка' : '😴 Rest and stretching';
      case 4: return ru ? '🟡 Темповый бег 30 мин' : '🟡 Tempo run 30 min';
      case 5: return ru ? '🟢 Лёгкий бег 30 мин' : '🟢 Easy run 30 min';
      case 6: return ru ? '🔴 Длинная пробежка 16 км' : '🔴 Long run 16 km';
      case 7: return ru ? '😴 Полный отдых или йога' : '😴 Full rest or yoga';
      default: return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    final colorScheme = Theme.of(context).colorScheme;
    final isRu = languageCode == 'ru';
    const almatyTemp = 14.0;

    return AnimatedBuilder(
      animation: Listenable.merge([workoutHistory, _activeFriendService]),
      builder: (context, child) {
        final totalDistance = workoutHistory.totalDistanceKm.toStringAsFixed(1);
        final totalRuns = workoutHistory.totalWorkouts.toString();
        final avgPace = _formatPace(workoutHistory.averagePaceMinPerKm);
        final thisWeek = _thisWeekDistanceKm.toStringAsFixed(1);
        final todayText = _todayPlan(DateTime.now().weekday, isRu);

        return Scaffold(
          body: SafeArea(
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isRu
                                ? 'Привет, ${user?.firstName ?? "Арысланбек"}! 🏃'
                                : 'Hello, ${user?.firstName ?? "Runner"}! 🏃',
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isRu
                                ? 'Небольшой прогресс с каждой пробежкой.'
                                : 'A little progress, every run.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: FilledButton.icon(
                          key: const ValueKey('dashboard-record-run'),
                          onPressed: onRecordRun,
                          icon: const Icon(Icons.play_circle_filled_rounded, size: 28),
                          label: Text(strings.recordRun,
                              style: const TextStyle(
                                  fontSize: 17, fontWeight: FontWeight.w700)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      AppSurfaceCard(
                        child: Row(children: [
                          Text(_weatherEmoji(almatyTemp),
                              style: const TextStyle(fontSize: 38)),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Text('Almaty  ${almatyTemp.round()}°C',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(fontWeight: FontWeight.w700)),
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                        color: colorScheme.primaryContainer,
                                        borderRadius: BorderRadius.circular(8)),
                                    child: Text(
                                      isRu ? 'Сейчас' : 'Now',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                              color: colorScheme.onPrimaryContainer),
                                    ),
                                  ),
                                ]),
                                const SizedBox(height: 4),
                                Text(
                                  _clothingAdvice(almatyTemp, isRu),
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                          color: colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                        ]),
                      ),
                      const SizedBox(height: 14),
                      AppSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Icon(Icons.today_rounded,
                                  size: 20, color: colorScheme.primary),
                              const SizedBox(width: 8),
                              Text(strings.todayPlanTitle,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.w600)),
                            ]),
                            const SizedBox(height: 10),
                            if (todayText != null)
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                    color: colorScheme.primaryContainer
                                        .withAlpha(100),
                                    borderRadius: BorderRadius.circular(12)),
                                child: Row(children: [
                                  Icon(Icons.directions_run_rounded,
                                      color: colorScheme.primary, size: 20),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(todayText,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                                fontWeight: FontWeight.w500)),
                                  ),
                                ]),
                              )
                            else
                              Text(strings.noTodayPlan,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                          color:
                                              colorScheme.onSurfaceVariant)),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),
                      AppSurfaceCard(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(strings.overview, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(child: _StatCard(title: strings.thisWeek, value: thisWeek, subtitle: 'km', icon: Icons.directions_run_rounded, color: colorScheme.primary)),
                                  const SizedBox(width: 12),
                                  Expanded(child: _StatCard(title: strings.totalRuns, value: totalRuns, subtitle: strings.workouts, icon: Icons.timeline_rounded, color: Colors.orange)),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(child: _StatCard(title: strings.avgPace, value: avgPace, subtitle: 'min/km', icon: Icons.speed_rounded, color: Colors.green)),
                                  const SizedBox(width: 12),
                                  Expanded(child: _StatCard(title: strings.totalDistance, value: totalDistance, subtitle: 'km', icon: Icons.route_rounded, color: Colors.blue)),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.history_rounded,
                                        size: 20, color: colorScheme.primary),
                                    const SizedBox(width: 8),
                                    Text(
                                      strings.recentActivities,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(fontWeight: FontWeight.w600),
                                    ),
                                  ],
                                ),
                                if (workoutHistory.workouts.isNotEmpty)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primaryContainer,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Text(
                                      '${workoutHistory.workouts.length}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: colorScheme.onPrimaryContainer,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (workoutHistory.workouts.isEmpty)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  strings.noRecentActivities,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodyMedium
                                      ?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                ),
                              )
                            else
                              ...workoutHistory.workouts.take(4).map(
                                (run) => _RecentRunCard(
                                  run: run,
                                  formatPace: _formatPace,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(children: [
                                  Icon(Icons.people_outline_rounded,
                                      size: 20, color: colorScheme.primary),
                                  const SizedBox(width: 8),
                                  Text(strings.friendActivity,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium
                                          ?.copyWith(fontWeight: FontWeight.w600)),
                                ]),
                                TextButton.icon(
                                  key: const ValueKey('add-friend-button'),
                                  icon: const Icon(Icons.person_add_outlined, size: 18),
                                  onPressed: () =>
                                      _showAddFriendDialog(context, strings),
                                  label: Text(strings.addFriend),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            ..._activeFriendService.feed.take(4).map((a) =>
                                _FriendActivityTile(
                                  activity: a,
                                  onKudos: () => _activeFriendService.toggleKudos(a.id),
                                )),
                          ],
                        ),
                      ),
                    ]),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showAddFriendDialog(BuildContext context, AppStrings strings) {
    showDialog<void>(
      context: context,
      builder: (ctx) => _FindFriendDialog(
        friendService: _activeFriendService,
        strings: strings,
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.color,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: Theme.of(context)
                .textTheme
                .bodySmall
                ?.copyWith(color: colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _FriendActivityTile extends StatelessWidget {
  const _FriendActivityTile({
    required this.activity,
    required this.onKudos,
  });

  final FriendActivity activity;
  final VoidCallback onKudos;

  String _formatPace(double pace) {
    if (pace <= 0) return '--:--';
    final m = pace.floor();
    final s = ((pace - m) * 60).round();
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: cs.primaryContainer,
            child: Text(
              activity.friend.firstName[0].toUpperCase(),
              style: TextStyle(
                  fontWeight: FontWeight.w700, color: cs.onPrimaryContainer),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  activity.friend.firstName,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w600),
                ),
                Text(
                  '${activity.distanceKm.toStringAsFixed(1)} km · '
                  '${_formatPace(activity.paceMinPerKm)} /km · '
                  '${_timeAgo(activity.date)}',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          GestureDetector(
            key: ValueKey('kudos-${activity.id}'),
            onTap: onKudos,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: activity.hasGivenKudos
                    ? cs.primary.withAlpha(30)
                    : cs.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    activity.hasGivenKudos
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
                    size: 16,
                    color: activity.hasGivenKudos ? cs.primary : cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${activity.kudosCount}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: activity.hasGivenKudos ? cs.primary : cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}


class _FindFriendDialog extends StatefulWidget {
  const _FindFriendDialog({required this.friendService, required this.strings});
  final FriendService friendService;
  final AppStrings strings;
  @override
  State<_FindFriendDialog> createState() => _FindFriendDialogState();
}
class _FindFriendDialogState extends State<_FindFriendDialog> {
  final _ctrl = TextEditingController();
  String _q = '';
  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final st = widget.strings;
    final matches = widget.friendService.searchUsers(_q);
    final clean = _q.trim().replaceFirst('@', '').toLowerCase();
    final canAdd = clean.isNotEmpty && !matches.any((m) => m.username.toLowerCase() == clean);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 400, maxHeight: 480),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Icon(Icons.person_search_rounded, color: cs.primary),
                const SizedBox(width: 8),
                Text(st.findFriend, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                IconButton(icon: const Icon(Icons.close_rounded), onPressed: () => Navigator.pop(context)),
              ]),
              const SizedBox(height: 10),
              TextField(
                key: const ValueKey('search-friend-input'),
                controller: _ctrl,
                autofocus: true,
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.alternate_email_rounded, size: 20),
                  hintText: st.searchFriendPlaceholder,
                  isDense: true,
                  filled: true,
                  fillColor: cs.surfaceContainerLow,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                ),
                onChanged: (v) => setState(() => _q = v),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  shrinkWrap: true,
                  children: [
                    if (canAdd) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(backgroundColor: cs.primaryContainer, child: Text(clean[0].toUpperCase(), style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w700))),
                        title: Text('@$clean'),
                        trailing: FilledButton(
                          key: ValueKey('follow-$clean'),
                          onPressed: () {
                            final added = widget.friendService.addFriendByUsername(clean);
                            setState(() {});
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added ? st.friendAdded : st.friendAlreadyExists)));
                          },
                          child: Text(st.follow),
                        ),
                      ),
                      const Divider(),
                    ],
                    ...matches.map((user) {
                      final isF = widget.friendService.isFriend(user.username);
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: CircleAvatar(backgroundColor: cs.primaryContainer, child: Text(user.firstName[0].toUpperCase(), style: TextStyle(color: cs.onPrimaryContainer, fontWeight: FontWeight.w700))),
                        title: Text(user.firstName, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text('@${user.username}', style: TextStyle(color: cs.onSurfaceVariant)),
                        trailing: isF
                            ? OutlinedButton.icon(onPressed: null, icon: const Icon(Icons.check_rounded, size: 16), label: Text(st.following))
                            : FilledButton(
                                key: ValueKey('follow-${user.username}'),
                                onPressed: () {
                                  final added = widget.friendService.followUser(user);
                                  setState(() {});
                                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(added ? st.friendAdded : st.friendAlreadyExists)));
                                },
                                child: Text(st.follow),
                              ),
                      );
                    }),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


class _RecentRunCard extends StatelessWidget {
  const _RecentRunCard({
    required this.run,
    required this.formatPace,
  });

  final WorkoutHistory run;
  final String Function(double) formatPace;

  String _formatDuration(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    final h = m ~/ 60;
    if (h > 0) {
      final remM = m % 60;
      return '${h}h ${remM}m';
    }
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inDays == 0 && date.day == now.day) {
      return 'Today, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    }
    return '${date.day} ${_monthName(date.month)}, ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
  }

  String _monthName(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    if (month >= 1 && month <= 12) return months[month - 1];
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final calories = (run.distanceKm * 65).round();

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: cs.primaryContainer,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.directions_run_rounded,
              color: cs.primary,
              size: 24,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '${run.distanceKm.toStringAsFixed(2)} km',
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    Text(
                      _formatDate(run.date),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontSize: 11,
                          ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(Icons.timer_outlined, size: 14, color: cs.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      _formatDuration(run.timeSeconds),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(width: 12),
                    Icon(Icons.speed_rounded, size: 14, color: cs.onSurfaceVariant),
                    const SizedBox(width: 4),
                    Text(
                      '${formatPace(run.paceMinPerKm)} /km',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: cs.secondaryContainer.withAlpha(80),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '$calories kcal',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: cs.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

