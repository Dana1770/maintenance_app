import 'dart:io';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/shared_widgets/task_log_item.dart';
import '../../../../core/shared_widgets/empty_state.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../auth/logic/session_cubit.dart';
import '../../../auth/logic/language_cubit.dart';
import '../../../../core/di/odoo_cubit.dart';
import '../../../../core/di/timer_service.dart';
import '../../../customers/ui/screens/periodic_customers_screen.dart';
import '../../../customers/ui/screens/emergency_customers_screen.dart';
import '../../../customers/ui/screens/create_emergency_task_screen.dart';
import '../../../maintenance/ui/screens/maintenance_screen.dart';
import '../../../profile/ui/screens/profile_screen.dart';
import '../../../auth/ui/screens/login_screen.dart';
import 'all_tasks_filter_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Strings helper – falls back to inline map so the screen works even if
//  AppLocalizations doesn't yet contain the new keys.
// ─────────────────────────────────────────────────────────────────────────────
class _S {
  final bool isAr;
  const _S(this.isAr);

  String get welcomeTitle     => isAr ? 'مرحباً، SPAREX' : 'Welcome, SPAREX';
  String get welcomeGreeting  => isAr ? '👋 أهلاً بك، {name}!'    : '👋 Hello, {name}!';
  String get welcomeSub       => isAr ? 'يوم سعيد وناجح في الصيانة اليوم.' : 'Have a great maintenance day!';
  String get todayGoals       => isAr ? 'أهداف اليوم'             : "Today's Goals";
  String get completedTasks   => isAr ? 'المهام المكتملة'          : 'Completed Tasks';
  String get sparePartsUsed   => isAr ? 'قطع الغيار المستخدمة'    : 'Spare Parts Used';
  String get visitsCompleted  => isAr ? 'الزيارات المنفذة'         : 'Visits Completed';
  String get donePct          => isAr ? 'منجز'                    : 'Done';
  String get emergency        => isAr ? 'حالة طارئة'               : 'Emergency';
  String get periodic         => isAr ? 'صيانة دورية'              : 'Periodic';
  String get maintenanceLog   => isAr ? 'سجل الصيانة'              : 'Maintenance Log';
  String get viewAll          => isAr ? 'عرض الكل'                 : 'View All';
  String get allTasks         => isAr ? 'كل المهام'                : 'All Tasks';
  String get responseTime     => isAr ? 'وقت الاستجابة'            : 'Response Time';
  String get tasks            => isAr ? 'المهام'                   : 'Tasks';
  String get schedule         => isAr ? 'الجدول'                   : 'Schedule';
  String get alerts           => isAr ? 'التنبيهات'               : 'Alerts';
  String get profile          => isAr ? 'الملف'                    : 'Profile';
  String get todayResponses   => isAr ? 'استجابات اليوم'           : "Today's Responses";
  String get tasksContrib     => isAr ? 'المهام المنجزة اليوم'     : 'Tasks worked on today';
  String get unknownCustomer  => isAr ? 'عميل غير معروف'           : 'Unknown Customer';
  String get logout           => isAr ? 'تسجيل الخروج'            : 'Logout';
  String get dashboard        => isAr ? 'الرئيسية'                 : 'Dashboard';
  String get pieces           => isAr ? 'قطعة'                    : 'pcs';
  String get visits           => isAr ? 'زيارة'                   : 'visits';

  String greet(String name) => welcomeGreeting.replaceAll('{name}', name);

  // Task status labels
  String statusLabel(String stage) {
    if (isAr) {
      switch (stage.toLowerCase()) {
        case 'done':        return 'مكتمل';
        case 'in_progress': return 'جاري';
        case 'scheduled':   return 'مجدول';
        default:            return stage;
      }
    } else {
      switch (stage.toLowerCase()) {
        case 'done':        return 'Done';
        case 'in_progress': return 'In Progress';
        case 'scheduled':   return 'Scheduled';
        default:            return stage;
      }
    }
  }

  Color statusColor(String stage) {
    switch (stage.toLowerCase()) {
      case 'done':        return const Color(0xFF4CAF50);
      case 'in_progress': return const Color(0xFFFF9800);
      case 'scheduled':   return const Color(0xFF2196F3);
      default:            return const Color(0xFF9E9E9E);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Date helper – returns today's date formatted dynamically
// ─────────────────────────────────────────────────────────────────────────────
String _formatTodayDate(bool isAr) {
  final now = DateTime.now();
  final monthsEn = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December'
  ];
  final monthsAr = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر'
  ];

  if (isAr) {
    return '${now.day} ${monthsAr[now.month - 1]} ${now.year}';
  }
  return '${now.day} ${monthsEn[now.month - 1]} ${now.year}';
}

// ─────────────────────────────────────────────────────────────────────────────

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});
  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<OdooCubit>().fetchAll();
    });
  }

  @override
  Widget build(BuildContext context) {
    final langCode = context.watch<LanguageCubit>().state.locale.languageCode;
    final s    = _S(langCode == 'ar');
    final isAr = langCode == 'ar';
    final dir  = isAr ? TextDirection.rtl : TextDirection.ltr;

    return Directionality(
      textDirection: dir,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        body: IndexedStack(
          index: _currentIndex,
          children: [
            _DashboardTab(onViewAll: () => setState(() => _currentIndex = 3)),
            const PeriodicCustomersScreen(),
            const ProfileScreen(),
            const AllTasksFilterScreen(),
          ],
        ),
        bottomNavigationBar: _BottomNavBar(
          s: s,
          isAr: isAr,
          currentIndex: _currentIndex,
          onTap: (i) => setState(() => _currentIndex = i),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Dashboard Tab — the actual dashboard content (previously _buildBody)
// ─────────────────────────────────────────────────────────────────────────────
class _DashboardTab extends StatefulWidget {
  final VoidCallback onViewAll;
  const _DashboardTab({required this.onViewAll});
  @override
  State<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<_DashboardTab> {
  @override
  Widget build(BuildContext context) {
    final session  = context.watch<SessionCubit>();
    final odoo     = context.watch<OdooCubit>();
    final langCode = context.watch<LanguageCubit>().state.locale.languageCode;
    final s        = _S(langCode == 'ar');
    final isAr     = langCode == 'ar';

    return ListenableBuilder(
      listenable: TimerService.instance,
      builder: (context, _) => _buildBody(context, s, isAr, session, odoo),
    );
  }

  Widget _buildBody(BuildContext context, _S s, bool isAr,
      SessionCubit session, OdooCubit odoo) {
    final total      = odoo.totalTasks;
    final done       = odoo.doneTasks;
    final emergency  = odoo.emergencyTasks.length;
    final periodic   = odoo.periodicTasks.length;
    final spareParts = odoo.sparePartsTasks.length;
    final visits     = odoo.periodicTasks.length;

    final double progress = total > 0 ? (done / total).clamp(0.0, 1.0) : 0.0;
    final int progressPct = (progress * 100).round();

    // All tasks for maintenance log
    final List<Map<String, dynamic>> fullTasks = [
      ...odoo.emergencyTasks,
      ...odoo.periodicTasks,
    ];
    final List<Map<String, dynamic>> allTasks = fullTasks.take(4).toList();

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => odoo.fetchAll(),
        color: AppTheme.primary,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
            children: [

                  // ── Top bar ───────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        GestureDetector(
                          onTap: () => showModalBottomSheet(
                            context: context,
                            backgroundColor: Colors.transparent,
                            isScrollControlled: true,
                            builder: (_) => _AppDrawer(s: s, isAr: isAr),
                          ),
                          child: const Icon(Icons.menu,
                              color: Color(0xFF1A1A2E), size: 26),
                        ),
                        Text(
                          s.welcomeTitle,
                          style: _font(isAr,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF1A1A2E)),
                        ),
                        const SizedBox(width: 26),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Welcome Card ──────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: const Color.fromRGBO(255, 248, 230, 0.9),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  s.greet(session.name.isNotEmpty
                                      ? session.name
                                      : (isAr ? 'أحمد' : 'Ahmed')),
                                  style: _font(isAr,
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: const Color(0xFF1A1A2E)),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  s.welcomeSub,
                                  style: _font(isAr,
                                      fontSize: 13,
                                      color: const Color(0xFF6B7280)),
                                ),
                                const SizedBox(height: 12),
                                Align(
                                  alignment: isAr
                                      ? Alignment.centerRight
                                      : Alignment.centerLeft,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 16, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF57C00),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _formatTodayDate(isAr), // ✅ Dynamic date
                                      style: _font(isAr,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 16),
                          _buildAvatar(session),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── أهداف اليوم label ─────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Text(
                      s.todayGoals,
                      style: _font(isAr,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: const Color(0xFF1A1A2E)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Goals Card ────────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          )
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          if (!isAr) ...[
                            // LTR: circle left, bars right
                            _circularProgress(progressPct, progress, s, isAr),
                            const SizedBox(width: 20),
                            Expanded(child: _goalBars(
                                done, total, spareParts, visits, progress, s)),
                          ] else ...[
                            // RTL: bars left, circle right
                            Expanded(child: _goalBars(
                                done, total, spareParts, visits, progress, s)),
                            const SizedBox(width: 20),
                            _circularProgress(progressPct, progress, s, isAr),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // ── Emergency & Periodic ──────────────────────────────
                  // NOTE: Directionality(RTL) reverses Row children visually.
                  // First child in RTL Row = appears on the RIGHT side.
                  // AR: Emergency RIGHT, Periodic LEFT  → Emergency first
                  // EN: Emergency RIGHT, Periodic LEFT  → Periodic first (LTR)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      children: isAr ? [
                        // RTL: first = visual RIGHT → Emergency right, Periodic left
                        Expanded(child: _statCard(
                          icon: Icons.emergency_rounded,
                          iconColor: const Color(0xFFE53935),
                          bg: const Color(0xFFFFF0F0),
                          label: s.emergency,
                          count: emergency,
                          isAr: isAr,
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => const CreateEmergencyTaskScreen())),
                        )),
                        const SizedBox(width: 12),
                        Expanded(child: _statCard(
                          icon: Icons.history_rounded,
                          iconColor: const Color(0xFF2196F3),
                          bg: const Color(0xFFEFF6FF),
                          label: s.periodic,
                          count: periodic,
                          isAr: isAr,
                          onTap: () => Navigator.push(context,
                              MaterialPageRoute(
                                  builder: (_) => const PeriodicCustomersScreen())),
                        )),
                      ] : [
                        // LTR: first = visual LEFT → Emergency left, Periodic right
                        Expanded(child: _statCard(
                          icon: Icons.emergency_rounded,
                          iconColor: const Color(0xFFE53935),
                          bg: const Color(0xFFFFF0F0),
                          label: s.emergency,
                          count: emergency,
                          isAr: isAr,
                          onTap: () => Navigator.push(context, MaterialPageRoute(
                              builder: (_) => const CreateEmergencyTaskScreen())),
                        )),
                        const SizedBox(width: 12),
                        Expanded(child: _statCard(
                          icon: Icons.history_rounded,
                          iconColor: const Color(0xFF2196F3),
                          bg: const Color(0xFFEFF6FF),
                          label: s.periodic,
                          count: periodic,
                          isAr: isAr,
                          onTap: () => Navigator.push(context,
                              MaterialPageRoute(
                                  builder: (_) => const PeriodicCustomersScreen())),
                        )),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),

                  // ── سجل الصيانة ───────────────────────────────────────
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          s.maintenanceLog,
                          style: _font(isAr,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: const Color(0xFF1A1A2E)),
                        ),
                        if (fullTasks.length > 4)
                          GestureDetector(
                            onTap: widget.onViewAll,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                Text(
                                  s.viewAll,
                                  style: _font(isAr,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primary),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  isAr ? Icons.chevron_right : Icons.chevron_right,
                                  size: 16,
                                  color: AppTheme.primary,
                                ),
                              ]),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),

                  // ── Task Log List ─────────────────────────────────────
                  if (odoo.tasksState == LoadState.loading)
                    const Center(
                        child: Padding(
                          padding: EdgeInsets.all(24),
                          child: CircularProgressIndicator(),
                        ))
                  else if (allTasks.isEmpty)
                    EmptyState(
                      message: isAr ? 'لا توجد مهام لليوم' : 'No tasks for today',
                      icon: Icons.task_outlined,
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Column(
                        children: allTasks.map((task) {
                          return TaskLogItem(
                            task: task,
                            isAr: isAr,
                            unknownCustomerLabel: s.unknownCustomer,
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
        );
  }

  // ── Sub-widgets ─────────────────────────────────────────────────────────────

  // ── Avatar helper ────────────────────────────────────────────────────────
  Widget _buildAvatar(SessionCubit session) {
    final hasPhoto = session.photoPath.isNotEmpty &&
        File(session.photoPath).existsSync();
    return Container(
      width: 64, height: 64,
      decoration: const BoxDecoration(shape: BoxShape.circle),
      child: ClipOval(
        child: hasPhoto
            ? Image.file(
          File(session.photoPath),
          width: 64, height: 64,
          fit: BoxFit.cover,
        )
            : Container(
          color: const Color(0xFFFF9800).withOpacity(0.2),
          child: const Icon(Icons.person,
              size: 36, color: Color(0xFFFF9800)),
        ),
      ),
    );
  }

  Widget _circularProgress(int pct, double progress, _S s, bool isAr) {
    return SizedBox(
      width: 80, height: 80,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: 80, height: 80,
            child: CircularProgressIndicator(
              value: progress,
              strokeWidth: 8,
              backgroundColor: const Color(0xFFE5E7EB),
              valueColor: const AlwaysStoppedAnimation<Color>(const Color(0xFFFF9800)),
            ),
          ),
          Column(mainAxisSize: MainAxisSize.min, children: [
            Text('%$pct',
                style: _font(isAr,
                    fontSize: 16,
                    fontWeight: FontWeight.w900,
                    color: const Color(0xFF1A1A2E))),
            Text(s.donePct,
                style: _font(isAr,
                    fontSize: 10,
                    color: const Color(0xFF6B7280))),
          ]),
        ],
      ),
    );
  }

  Widget _goalBars(int done, int total, int spareParts, int visits,
      double progress, _S s) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _goalRow(
          label: s.completedTasks,
          value: '$done / $total',
          progress: progress,
          color: const Color(0xFFFF9800),
        ),
        const SizedBox(height: 14),
        _goalRow(
          label: s.sparePartsUsed,
          value: '$spareParts ${s.pieces}',
          progress: spareParts > 0 ? (spareParts / 20).clamp(0.0, 1.0) : 0.4,
          color: Colors.green,
        ),
        const SizedBox(height: 14),
        _goalRow(
          label: s.visitsCompleted,
          value: '$visits ${s.visits}',
          progress: visits > 0 ? (visits / 10).clamp(0.0, 1.0) : 0.15,
          color: const Color(0xFFE57373),
          isAlert: visits == 0,
        ),
      ],
    );
  }

  Widget _goalRow({
    required String label,
    required String value,
    required double progress,
    required Color color,
    bool isAlert = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 12, color: Color(0xFF6B7280))),
            ),
            Text(value,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1A1A2E))),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: isAlert ? 0.15 : progress,
            backgroundColor: const Color(0xFFF3F4F6),
            valueColor: AlwaysStoppedAnimation<Color>(
                isAlert ? const Color(0xFFFF9800) : color),
            minHeight: 8,
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required Color iconColor,
    required Color bg,
    required String label,
    required int count,
    required bool isAr,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            color: bg, borderRadius: BorderRadius.circular(18)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: iconColor, size: 28),
            const SizedBox(height: 8),
            Text(label,
                textAlign: TextAlign.start,
                style: _font(isAr,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF1A1A2E))),
            const SizedBox(height: 4),
            Text(
              count < 10 ? '0$count' : '$count',
              style: _font(isAr,
                  fontSize: 28,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF1A1A2E)),
            ),
          ],
        ),
      ),
    );
  }

}

// ─────────────────────────────────────────────────────────────────────────────
//  Bottom Nav Bar
// ─────────────────────────────────────────────────────────────────────────────
class _BottomNavBar extends StatelessWidget {
  final _S s;
  final bool isAr;
  final int currentIndex;
  final ValueChanged<int> onTap;
  const _BottomNavBar({
    required this.s,
    required this.isAr,
    required this.currentIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 20,
              offset: const Offset(0, -4))
        ],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _navItem(label: s.tasks,
                  icon: Icons.check_circle_rounded,
                  isActive: currentIndex == 0,
                  isAr: isAr,
                  onTap: () => onTap(0)),
              _navItem(label: s.schedule,
                  icon: Icons.calendar_month_rounded,
                  isActive: currentIndex == 1,
                  isAr: isAr,
                  onTap: () => onTap(1)),
              _navItem(label: s.allTasks,
                  icon: Icons.list_alt_rounded,
                  isActive: currentIndex == 3,
                  isAr: isAr,
                  onTap: () => onTap(3)),
              _navItem(label: s.profile,
                  icon: Icons.person_outline_rounded,
                  isActive: currentIndex == 2,
                  isAr: isAr,
                  onTap: () => onTap(2)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _navItem({
    required String label,
    required IconData icon,
    required bool isActive,
    required bool isAr,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isActive
                ? AppTheme.primary.withOpacity(0.15)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon,
              size: 24,
              color: isActive ? AppTheme.primary : const Color(0xFF9CA3AF)),
        ),
        const SizedBox(height: 2),
        Text(label,
            style: _font(isAr,
                fontSize: 10,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? AppTheme.primary : const Color(0xFF9CA3AF))),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  App Drawer
// ─────────────────────────────────────────────────────────────────────────────
class _AppDrawer extends StatelessWidget {
  final _S s;
  final bool isAr;
  const _AppDrawer({required this.s, required this.isAr});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionCubit>();
    return Container(
      decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 32),
      child: SingleChildScrollView(
        child: Directionality(
          textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
                width: 40, height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 24),
            Row(children: [
              Container(
                  width: 52, height: 52,
                  decoration: const BoxDecoration(
                      color: AppTheme.primary, shape: BoxShape.circle),
                  child: (session.photoPath.isNotEmpty &&
                      File(session.photoPath).existsSync())
                      ? ClipOval(
                    child: Image.file(
                      File(session.photoPath),
                      width: 52, height: 52,
                      fit: BoxFit.cover,
                    ),
                  )
                      : const Icon(Icons.person,
                      color: Colors.white, size: 28)),
              const SizedBox(width: 14),
              Expanded(
                child: Text(
                  session.name.isNotEmpty
                      ? session.name
                      : (isAr ? 'فني الصيانة' : 'Technician'),
                  style: _font(isAr,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1A1A2E)),
                ),
              ),
            ]),
            const SizedBox(height: 20),
            const Divider(),
            const SizedBox(height: 8),
            _item(context,
                icon: Icons.dashboard_outlined,
                label: s.dashboard,
                onTap: () => Navigator.pop(context)),
            _item(context,
                icon: Icons.calendar_today_outlined,
                label: s.periodic,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context,
                      MaterialPageRoute(
                          builder: (_) => const PeriodicCustomersScreen()));
                }),
            _item(context,
                icon: Icons.emergency_outlined,
                label: s.emergency,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context, MaterialPageRoute(
                          builder: (_) => const CreateEmergencyTaskScreen()));
                }),
            _item(context,
                icon: Icons.person_outline,
                label: s.profile,
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(context,
                      MaterialPageRoute(
                          builder: (_) => const ProfileScreen()));
                }),
            const SizedBox(height: 8),
            const Divider(),
            const SizedBox(height: 8),
            _item(context,
                icon: Icons.logout,
                label: s.logout,
                color: AppTheme.error,
                onTap: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20)),
                      backgroundColor: Colors.white,
                      contentPadding: const EdgeInsets.fromLTRB(24, 28, 24, 16),
                      content: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: AppTheme.error.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(Icons.logout_rounded,
                                size: 30, color: AppTheme.error),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            isAr ? 'تسجيل الخروج' : 'Log Out',
                            style: GoogleFonts.inter(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                                color: const Color(0xFF1A1A2E)),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            isAr
                                ? 'هل أنت متأكد أنك تريد تسجيل الخروج من حسابك؟'
                                : 'Are you sure you want to log out of your account?',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.inter(
                                fontSize: 13,
                                color: const Color(0xFF6B7280),
                                height: 1.5),
                          ),
                          const SizedBox(height: 24),
                          Row(children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  side: const BorderSide(
                                      color: Color(0xFFE5E7EB)),
                                ),
                                child: Text(
                                  isAr ? 'إلغاء' : 'Cancel',
                                  style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF6B7280)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: AppTheme.error,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(
                                  isAr ? 'خروج' : 'Log Out',
                                  style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600),
                                ),
                              ),
                            ),
                          ]),
                        ],
                      ),
                    ),
                  );
                  if (confirmed != true) return;
                  if (!context.mounted) return;
                  context.read<OdooCubit>().reset();
                  await context.read<SessionCubit>().logout();
                  if (context.mounted) {
                    Navigator.pop(context);
                    Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                            (_) => false);
                  }
                }),
          ]),
        ),
      ),
    );
  }

  Widget _item(BuildContext context,
      {required IconData icon,
        required String label,
        required VoidCallback onTap,
        Color? color}) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: Container(
        width: 40, height: 40,
        decoration: BoxDecoration(
            color: (color ?? AppTheme.primary).withOpacity(0.1),
            borderRadius: BorderRadius.circular(12)),
        child: Icon(icon, color: color ?? AppTheme.primary, size: 20),
      ),
      title: Text(label,
          style: _font(isAr,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: color ?? const Color(0xFF1A1A2E))),
      trailing: Icon(
          isAr ? Icons.chevron_left : Icons.chevron_right,
          color: Colors.grey.shade400, size: 20),
      onTap: onTap,
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Worked Tasks Bottom Sheet
// ─────────────────────────────────────────────────────────────────────────────
class _WorkedTasksSheet extends StatelessWidget {
  final List<Map<String, dynamic>> tasks;
  final _S s;
  final bool isAr;
  const _WorkedTasksSheet(
      {required this.tasks, required this.s, required this.isAr});

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        padding:
        const EdgeInsets.only(top: 24, left: 24, right: 24, bottom: 32),
        decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
        constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                  width: 40, height: 4,
                  decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2))),
            ),
            const SizedBox(height: 24),
            Text(s.todayResponses,
                style: _font(isAr,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF1A1A2E))),
            const SizedBox(height: 8),
            Text(s.tasksContrib,
                style: _font(isAr,
                    fontSize: 14, color: const Color(0xFF6B7280))),
            const SizedBox(height: 16),
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: tasks.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (ctx, i) {
                  final t = tasks[i];
                  final pName = (t['partner_id'] is List &&
                      (t['partner_id'] as List).length > 1)
                      ? (t['partner_id'] as List)[1].toString()
                      : s.unknownCustomer;
                  return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      width: 44, height: 44,
                      decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.1),
                          shape: BoxShape.circle),
                      child: const Icon(Icons.task_alt,
                          color: AppTheme.primary, size: 20),
                    ),
                    title: Text(t['name'] ?? (isAr ? 'مهمة' : 'Task'),
                        style: _font(isAr,
                            fontWeight: FontWeight.w700, fontSize: 14)),
                    subtitle: Text(pName,
                        style: _font(isAr,
                            color: const Color(0xFF6B7280), fontSize: 12)),
                    trailing: Icon(
                        isAr ? Icons.chevron_left : Icons.chevron_right,
                        size: 20, color: Colors.grey),
                    onTap: () => Navigator.pop(ctx),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Font helper – Cairo for Arabic, Inter for English
// ─────────────────────────────────────────────────────────────────────────────
TextStyle _font(
    bool isAr, {
      double fontSize = 14,
      FontWeight fontWeight = FontWeight.w400,
      Color color = const Color(0xFF1A1A2E),
    }) {
  return isAr
      ? GoogleFonts.cairo(
      fontSize: fontSize, fontWeight: fontWeight, color: color)
      : GoogleFonts.inter(
      fontSize: fontSize, fontWeight: fontWeight, color: color);
}