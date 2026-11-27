import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/shared_widgets/app_nav_bar.dart';
import '../../../../core/shared_widgets/app_widgets.dart';
import '../../../../core/di/odoo_cubit.dart';
import '../../../../core/shared_widgets/empty_state.dart';
import '../../../../core/l10n/app_localizations.dart';
import '../../../auth/logic/language_cubit.dart';
import './customer_detail_screen.dart';
import './periodic_customers_screen.dart';
import './emergency_customers_screen.dart';
import './satisfaction_screen.dart';
// import 'spare_parts_tasks_screen.dart'; // SPARE PARTS — commented out
import '../../../maintenance/ui/screens/maintenance_screen.dart';

class TaskCustomersScreen extends StatefulWidget {
  final String title;
  // "periodic" | "emergency"
  final String initialFilter;

  const TaskCustomersScreen({
    super.key,
    required this.title,
    String? filterType,          // legacy param kept for compat
    List<Map<String, dynamic>>? tasks, // ignored — fetched internally now
  }) : initialFilter = filterType ?? 'periodic';

  @override
  State<TaskCustomersScreen> createState() => _TaskCustomersScreenState();
}

class _TaskCustomersScreenState extends State<TaskCustomersScreen> {
  String _search = '';
  late String _filterType;

  @override
  void initState() {
    super.initState();
    _filterType = widget.initialFilter;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final odoo = context.read<OdooCubit>();
      if (odoo.tasksState == LoadState.idle) await odoo.fetchMyTasks();
      if (odoo.customersState == LoadState.idle ||
          (odoo.customersState == LoadState.loaded &&
              odoo.customers.isEmpty)) {
        await odoo.fetchCustomers();
      }
    });
  }

  // ── Tasks based on current filter ────────────────────────────────────────
  List<Map<String, dynamic>> _currentTasks(OdooCubit odoo) {
    return _filterType == 'emergency'
        ? odoo.emergencyTasks
        : odoo.periodicTasks;
  }

  // ── Unique customers derived from the filtered task list ─────────────────
  List<Map<String, dynamic>> _buildCustomers(OdooCubit odoo) {
    final tasks = _currentTasks(odoo);
    final Map<int, Map<String, dynamic>> seen = {};

    for (final task in tasks) {
      final partner = task['partner_id'];
      if (partner == null || partner == false) continue;
      final partnerList = partner as List;
      if (partnerList.length < 2) continue;
      final id   = partnerList[0] as int;
      final name = partnerList[1].toString();
      if (!seen.containsKey(id)) {
        final full = odoo.customers.where((c) => c['id'] == id).toList();
        seen[id] = full.isNotEmpty
            ? full.first
            : {'id': id, 'name': name, 'city': '', 'street': '', 'phone': ''};
      }
    }

    var list = seen.values.toList();

    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      list = list.where((c) {
        final nameMatch = c['name'].toString().toLowerCase().contains(q);
        final cityMatch = (c['city'] ?? '').toString().toLowerCase().contains(q);
        final streetMatch = (c['street'] ?? '').toString().toLowerCase().contains(q);
        final taskMatch = _tasksForPartner(odoo, c['id'] as int).any(
                (t) => (t['name'] ?? '').toString().toLowerCase().contains(q));
        return nameMatch || cityMatch || streetMatch || taskMatch;
      }).toList();
    }

    return list;
  }

  // ── Tasks for a specific partner ─────────────────────────────────────────
  List<Map<String, dynamic>> _tasksForPartner(OdooCubit odoo, int partnerId) =>
      _currentTasks(odoo).where((t) {
        final p = t['partner_id'];
        if (p == null || p == false) return false;
        final pList = p as List;
        return pList.isNotEmpty && pList[0] == partnerId;
      }).toList();

  Color _badgeColor() {
    return _filterType == 'emergency'
        ? const Color(0xFFFF5722)
        : AppTheme.primary;
  }

  String _badgeLabel() {
    final l = AppLocalizations.of(context);
    return _filterType == 'emergency' ? l.t('emergency_tab') : l.t('periodic_tab');
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    final odoo      = context.watch<OdooCubit>();
    final l         = AppLocalizations.of(context);
    context.watch<LanguageCubit>();
    final customers = _buildCustomers(odoo);
    final isLoading = odoo.tasksState     == LoadState.loading ||
        odoo.customersState == LoadState.loading;

    final badgeColor = _badgeColor();
    final badgeLabel = _badgeLabel();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppNavBar(
        title: l.t('views'),
        backgroundColor: Colors.white,
        showBack: false,
      ),
      body: SafeArea(
          top: false,
        child: Column(
        children: [

          // ── Search bar + filter selector (same row) ─────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
            child: Row(
              children: [
                // Search field
                Expanded(
                  child: Container(
                    height: 46,
                    decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.grey.shade200)),
                    child: Row(children: [
                      const SizedBox(width: 14),
                      Icon(Icons.search, color: AppTheme.textGrey, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          onChanged: (v) => setState(() => _search = v.toLowerCase()),
                          style: GoogleFonts.inter(
                              fontSize: 14, color: AppTheme.textDark),
                          decoration: InputDecoration(
                            hintText: l.t('search_clients'),
                            hintStyle: GoogleFonts.inter(
                                fontSize: 13, color: AppTheme.textGrey),
                            border: InputBorder.none,
                            isDense: true,
                          ),
                        ),
                      ),
                      if (_search.isNotEmpty)
                        IconButton(
                          icon: Icon(Icons.close,
                              size: 16, color: AppTheme.textGrey),
                          onPressed: () => setState(() => _search = ''),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                              minWidth: 36, minHeight: 36),
                        ),
                    ]),
                  ),
                ),

                const SizedBox(width: 10),

                // Filter selection button (popup menu)
                PopupMenuButton<String>(
                  onSelected: (value) {
                    setState(() {
                      _filterType = value;
                      _search = '';
                    });
                  },
                  offset: const Offset(0, 52),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                  elevation: 4,
                  itemBuilder: (_) => [
                    _filterMenuItem('periodic',    'Periodic',    AppTheme.primary,             Icons.autorenew),
                    // _filterMenuItem('emergency',   'Emergency',   const Color(0xFFFF5722),       Icons.warning_amber_rounded), // EMERGENCY — commented out
                    // _filterMenuItem('survey',      'Survey',      AppTheme.success,        Icons.rate_review_outlined),    // SURVEY — commented out
                    // _filterMenuItem('spare_parts', 'Spare Parts', const Color(0xFF3F51B5), Icons.build_outlined), // SPARE PARTS — commented out
                  ],
                  child: Container(
                    height: 46,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: badgeColor,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          badgeLabel,
                          style: GoogleFonts.inter(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.white),
                        ),
                        const SizedBox(width: 4),
                        const Icon(Icons.keyboard_arrow_down,
                            color: Colors.white, size: 18),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ── Customer count ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(children: [
              Text(
                '${customers.length} ${l.t('customers')}',
                style: GoogleFonts.inter(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.textGrey),
              ),
            ]),
          ),

          // ── Customer list ───────────────────────────────────────────
          Expanded(
            child: RefreshIndicator(
              color: AppTheme.primary,
              onRefresh: () async {
                await odoo.fetchMyTasks();
                await odoo.fetchCustomers();
              },
              child: isLoading
                ? const Center(
                child: CircularProgressIndicator(
                    color: AppTheme.primary))
                : customers.isEmpty
                ? _emptyState(odoo)
                : ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: customers.length,
              separatorBuilder: (_, __) =>
              const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final c      = customers[i];
                final cTasks = _tasksForPartner(odoo, c['id'] as int);
                final city   = (c['city'] == null || c['city'] == false) ? '' : c['city'].toString();
                final street = (c['street'] == null || c['street'] == false) ? '' : c['street'].toString();
                final addr   = [street, city]
                    .where((s) => s.isNotEmpty)
                    .join(', ');

                // Highlight matching task names in card
                final matchingTasks = _search.isNotEmpty
                    ? cTasks
                    .where((t) => (t['name'] ?? '')
                    .toString()
                    .toLowerCase()
                    .contains(_search))
                    .map((t) => (t['name'] ?? '').toString())
                    .take(2)
                    .toList()
                    : <String>[];

                return _CustomerTile(
                  customer      : c,
                  address       : addr,
                  tasks         : cTasks,
                  badgeLabel    : badgeLabel,
                  badgeColor    : badgeColor,
                  filterType    : _filterType,
                  matchingTasks : matchingTasks,
                  searchQuery   : _search,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => CustomerDetailScreen(
                        customer  : c,
                        tasks     : cTasks,
                        filterType: _filterType,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          ) ],
      ),
    ),
      );
  }

  Widget _emptyState(OdooCubit odoo) {
    final l = AppLocalizations.of(context);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        EmptyState(
          message: _search.isNotEmpty
              ? l.t('no_parts_found')
              : odoo.tasksError != null
              ? '${l.t('retry')}: ${odoo.tasksError}'
              : _currentTasks(odoo).isEmpty
              ? l.t('all_tasks')
              : l.t('views'),
          icon: Icons.people_outline,
        ),
        ElevatedButton.icon(
          onPressed: () {
            odoo.fetchMyTasks();
            odoo.fetchCustomers();
          },
          style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.primary,
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10))),
          icon: const Icon(Icons.refresh, color: Colors.white, size: 16),
          label: Text(l.t('refresh'),
              style: GoogleFonts.inter(
                  color: Colors.white,
                  fontWeight: FontWeight.w600)),
        ),
      ],
    );
  }

  PopupMenuItem<String> _filterMenuItem(
      String value, String label, Color color, IconData icon) {
    final isActive = _filterType == value;
    return PopupMenuItem<String>(
      value: value,
      enabled: !isActive,
      child: Row(children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: color.withOpacity(isActive ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 16, color: color),
        ),
        const SizedBox(width: 12),
        Text(label,
            style: GoogleFonts.inter(
                fontSize: 13,
                fontWeight: isActive ? FontWeight.w700 : FontWeight.w500,
                color: isActive ? color : AppTheme.textDark)),
        if (isActive) ...[
          const Spacer(),
          Icon(Icons.check_circle, size: 16, color: color),
        ],
      ]),
    );
  }
}

// ── Customer tile ─────────────────────────────────────────────────────────
class _CustomerTile extends StatelessWidget {
  final Map<String, dynamic>       customer;
  final String                     address;
  final List<Map<String, dynamic>> tasks;
  final String                     badgeLabel;
  final Color                      badgeColor;
  final String                     filterType;
  final List<String>               matchingTasks;
  final String                     searchQuery;
  final VoidCallback               onTap;

  const _CustomerTile({
    required this.customer,
    required this.address,
    required this.tasks,
    required this.badgeLabel,
    required this.badgeColor,
    required this.filterType,
    required this.matchingTasks,
    required this.searchQuery,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final name     = (customer['name']?.toString() ?? '').trim().isEmpty
        ? 'Unknown'
        : customer['name'].toString().trim();
    final initials = name.isNotEmpty
        ? name.split(' ').where((w) => w.isNotEmpty).take(2).map((w) => w[0].toUpperCase()).join()
        : '?';

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2))
            ]),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
              child: Row(children: [
                // Avatar
                Container(
                  width: 46, height: 46,
                  decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.12),
                      shape: BoxShape.circle),
                  child: Center(
                    child: Text(initials,
                        style: GoogleFonts.inter(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: badgeColor)),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                          child: Text(name,
                              style: GoogleFonts.inter(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.textDark),
                              overflow: TextOverflow.ellipsis),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(6)),
                          child: Text(badgeLabel,
                              style: GoogleFonts.inter(
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white)),
                        ),
                      ]),
                      if (address.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Row(children: [
                          Icon(Icons.location_on_outlined,
                              size: 12, color: AppTheme.textGrey),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(address,
                                style: GoogleFonts.inter(
                                    fontSize: 11, color: AppTheme.textGrey),
                                overflow: TextOverflow.ellipsis),
                          ),
                        ]),
                      ],
                      // Matching task name pills
                      if (matchingTasks.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 4,
                          runSpacing: 4,
                          children: matchingTasks.map((taskName) {
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: AppTheme.primary.withOpacity(0.08),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.task_alt,
                                      size: 10,
                                      color: AppTheme.primary
                                          .withOpacity(0.7)),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(taskName,
                                        style: GoogleFonts.inter(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: AppTheme.primary),
                                        overflow: TextOverflow.ellipsis),
                                  ),
                                ],
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right,
                    color: Colors.grey.shade400, size: 20),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Row(children: [
                Icon(Icons.assignment_outlined,
                    size: 12, color: AppTheme.textGrey),
                const SizedBox(width: 4),
                Text(
                  tasks.isEmpty
                      ? 'No tasks'
                      : '${tasks.length} task${tasks.length == 1 ? '' : 's'}',
                  style: GoogleFonts.inter(
                      fontSize: 11, color: AppTheme.textGrey),
                ),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}