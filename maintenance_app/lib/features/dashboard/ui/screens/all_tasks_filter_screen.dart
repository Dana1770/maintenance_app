import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/shared_widgets/app_nav_bar.dart';
import '../../../../core/shared_widgets/task_log_item.dart';
import '../../../../core/shared_widgets/empty_state.dart';
import '../../../../core/di/odoo_cubit.dart';
import '../../../auth/logic/language_cubit.dart';

/// Task type filter options
enum TaskTypeFilter { all, emergency, periodic }

class AllTasksFilterScreen extends StatefulWidget {
  const AllTasksFilterScreen({super.key});

  @override
  State<AllTasksFilterScreen> createState() => _AllTasksFilterScreenState();
}

class _AllTasksFilterScreenState extends State<AllTasksFilterScreen> {
  TaskTypeFilter _typeFilter = TaskTypeFilter.all;
  DateTimeRange? _dateRange;
  final TextEditingController _searchCtrl = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _typeLabel(TaskTypeFilter f, bool isAr) {
    switch (f) {
      case TaskTypeFilter.all:
        return isAr ? 'الكل' : 'All';
      case TaskTypeFilter.emergency:
        return isAr ? 'طارئة' : 'Emergency';
      case TaskTypeFilter.periodic:
        return isAr ? 'دورية' : 'Periodic';
    }
  }

  Color _typeColor(TaskTypeFilter f) {
    switch (f) {
      case TaskTypeFilter.all:
        return AppTheme.primary;
      case TaskTypeFilter.emergency:
        return const Color(0xFFE53935);
      case TaskTypeFilter.periodic:
        return const Color(0xFF2196F3);
    }
  }

  List<Map<String, dynamic>> _applyFilters(
      List<Map<String, dynamic>> emergency,
      List<Map<String, dynamic>> periodic) {
    List<Map<String, dynamic>> tasks;
    switch (_typeFilter) {
      case TaskTypeFilter.all:
        tasks = [...emergency, ...periodic];
        break;
      case TaskTypeFilter.emergency:
        tasks = [...emergency];
        break;
      case TaskTypeFilter.periodic:
        tasks = [...periodic];
        break;
    }

    // Date filter
    if (_dateRange != null) {
      tasks = tasks.where((t) {
        final raw = t['scheduled_date'] ?? t['date_deadline'] ?? t['write_date'];
        if (raw == null || raw == false) return false;
        try {
          final date = DateTime.parse(raw.toString());
          return !date.isBefore(_dateRange!.start) &&
              !date.isAfter(_dateRange!.end.add(const Duration(days: 1)));
        } catch (_) {
          return true;
        }
      }).toList();
    }

    // Search filter
    if (_searchQuery.isNotEmpty) {
      final q = _searchQuery.toLowerCase();
      tasks = tasks.where((t) {
        final name = (t['name'] ?? '').toString().toLowerCase();
        final partner = (t['partner_id'] is List && (t['partner_id'] as List).length > 1)
            ? (t['partner_id'] as List)[1].toString().toLowerCase()
            : '';
        return name.contains(q) || partner.contains(q);
      }).toList();
    }

    return tasks;
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      initialDateRange: _dateRange,
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppTheme.primary,
            onPrimary: Colors.white,
            surface: Colors.white,
            onSurface: Color(0xFF1A1A2E),
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _dateRange = picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final langCode = context.watch<LanguageCubit>().state.locale.languageCode;
    final isAr = langCode == 'ar';
    final odoo = context.watch<OdooCubit>();

    final filtered = _applyFilters(odoo.emergencyTasks, odoo.periodicTasks);

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: SafeArea(
        child: Column(
          children: [
            // ── Tab Title Bar ──────────────────────────────────────────
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  Text(
                    isAr ? 'كل المهام' : 'All Tasks',
                    style: GoogleFonts.inter(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: const Color(0xFF1A1A2E),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${filtered.length}',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Filter Panel ───────────────────────────────────────────
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    // Search field
                    Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: const Color(0xFFF5F6FA),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _searchQuery = v),
                        decoration: InputDecoration(
                          hintText: isAr ? 'ابحث عن مهمة أو عميل...' : 'Search task or customer...',
                          hintStyle: GoogleFonts.inter(fontSize: 13, color: const Color(0xFF9CA3AF)),
                          prefixIcon: const Icon(Icons.search, size: 18, color: Color(0xFF9CA3AF)),
                          suffixIcon: _searchQuery.isNotEmpty
                              ? GestureDetector(
                                  onTap: () => setState(() {
                                    _searchCtrl.clear();
                                    _searchQuery = '';
                                  }),
                                  child: const Icon(Icons.close, size: 18, color: Color(0xFF9CA3AF)),
                                )
                              : null,
                          border: InputBorder.none,
                          contentPadding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Task type chips + date button
                    Row(
                      children: [
                        // Type chips
                        ...TaskTypeFilter.values.map((f) {
                          final active = _typeFilter == f;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: GestureDetector(
                              onTap: () => setState(() => _typeFilter = f),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                                decoration: BoxDecoration(
                                  color: active ? _typeColor(f) : const Color(0xFFF3F4F6),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  _typeLabel(f, isAr),
                                  style: GoogleFonts.inter(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: active ? Colors.white : const Color(0xFF6B7280),
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),

                        const Spacer(),

                        // Date range button
                        GestureDetector(
                          onTap: () => _pickDateRange(context),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                            decoration: BoxDecoration(
                              color: _dateRange != null
                                  ? AppTheme.primary.withOpacity(0.12)
                                  : const Color(0xFFF3F4F6),
                              borderRadius: BorderRadius.circular(20),
                              border: _dateRange != null
                                  ? Border.all(color: AppTheme.primary.withOpacity(0.4))
                                  : null,
                            ),
                            child: Row(mainAxisSize: MainAxisSize.min, children: [
                              Icon(Icons.calendar_today_rounded,
                                  size: 14,
                                  color: _dateRange != null ? AppTheme.primary : const Color(0xFF6B7280)),
                              const SizedBox(width: 5),
                              Text(
                                _dateRange != null
                                    ? '${_dateRange!.start.day}/${_dateRange!.start.month} – ${_dateRange!.end.day}/${_dateRange!.end.month}'
                                    : (isAr ? 'تاريخ' : 'Date'),
                                style: GoogleFonts.inter(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _dateRange != null ? AppTheme.primary : const Color(0xFF6B7280),
                                ),
                              ),
                            ]),
                          ),
                        ),

                        // Clear date
                        if (_dateRange != null) ...[
                          const SizedBox(width: 6),
                          GestureDetector(
                            onTap: () => setState(() => _dateRange = null),
                            child: Container(
                              width: 28, height: 28,
                              decoration: BoxDecoration(
                                color: const Color(0xFFE5E7EB),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: const Icon(Icons.close, size: 14, color: Color(0xFF6B7280)),
                            ),
                          ),
                        ],
                      ],
                    ),

                    // Active filters summary
                    if (_dateRange != null || _typeFilter != TaskTypeFilter.all || _searchQuery.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Row(children: [
                          const Icon(Icons.filter_list, size: 13, color: AppTheme.primary),
                          const SizedBox(width: 4),
                          Text(
                            isAr
                                ? '${filtered.length} نتيجة'
                                : '${filtered.length} result${filtered.length == 1 ? '' : 's'}',
                            style: GoogleFonts.inter(fontSize: 12, color: AppTheme.primary, fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(width: 8),
                          GestureDetector(
                            onTap: () => setState(() {
                              _typeFilter = TaskTypeFilter.all;
                              _dateRange = null;
                              _searchCtrl.clear();
                              _searchQuery = '';
                            }),
                            child: Text(
                              isAr ? 'مسح الكل' : 'Clear all',
                              style: GoogleFonts.inter(
                                  fontSize: 12,
                                  color: const Color(0xFF6B7280),
                                  decoration: TextDecoration.underline),
                            ),
                          ),
                        ]),
                      ),
                  ],
                ),
              ),

              const Divider(height: 1),

              // ── Task List ───────────────────────────────────────────────
              Expanded(
                child: odoo.tasksState == LoadState.loading
                    ? const Center(child: CircularProgressIndicator(color: AppTheme.primary))
                    : filtered.isEmpty
                        ? EmptyState(
                            message: isAr ? 'لا توجد مهام مطابقة' : 'No matching tasks',
                            icon: Icons.task_outlined,
                          )
                        : RefreshIndicator(
                            onRefresh: () => odoo.fetchAll(),
                            color: AppTheme.primary,
                            child: ListView.builder(
                              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                              itemCount: filtered.length,
                              itemBuilder: (ctx, i) => _TaskCard(
                                task: filtered[i],
                                isAr: isAr,
                                isEmergency: odoo.emergencyTasks.contains(filtered[i]),
                              ),
                            ),
                          ),
              ),
            ],
          ),
        ),
      )
    ;
  }
}

// ── Task Card ─────────────────────────────────────────────────────────────────
class _TaskCard extends StatelessWidget {
  final Map<String, dynamic> task;
  final bool isAr;
  final bool isEmergency;

  const _TaskCard({required this.task, required this.isAr, required this.isEmergency});

  String _formatDate(dynamic raw, bool isAr) {
    if (raw == null || raw == false) return isAr ? 'غير محدد' : 'Not set';
    try {
      final dt = DateTime.parse(raw.toString());
      final months = isAr
          ? ['يناير','فبراير','مارس','أبريل','مايو','يونيو','يوليو','أغسطس','سبتمبر','أكتوبر','نوفمبر','ديسمبر']
          : ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } catch (_) {
      return raw.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final partner = (task['partner_id'] is List && (task['partner_id'] as List).length > 1)
        ? (task['partner_id'] as List)[1].toString()
        : (isAr ? 'عميل غير معروف' : 'Unknown Customer');

    final stage = (task['stage_id'] is List && (task['stage_id'] as List).length > 1)
        ? (task['stage_id'] as List)[1].toString()
        : (task['kanban_state'] ?? '');

    final dateRaw = task['scheduled_date'] ?? task['date_deadline'] ?? task['write_date'];
    final dateStr = _formatDate(dateRaw, isAr);

    final typeColor = isEmergency ? const Color(0xFFE53935) : const Color(0xFF2196F3);
    final typeBg = isEmergency ? const Color(0xFFFFF0F0) : const Color(0xFFEFF6FF);
    final typeLabel = isEmergency
        ? (isAr ? 'طارئة' : 'Emergency')
        : (isAr ? 'دورية' : 'Periodic');
    final typeIcon = isEmergency ? Icons.emergency_rounded : Icons.history_rounded;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.04), blurRadius: 8, offset: const Offset(0, 2))],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Icon
            Container(
              width: 44, height: 44,
              decoration: BoxDecoration(color: typeBg, borderRadius: BorderRadius.circular(12)),
              child: Icon(typeIcon, color: typeColor, size: 22),
            ),
            const SizedBox(width: 12),

            // Content
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          task['name'] ?? (isAr ? 'مهمة' : 'Task'),
                          style: GoogleFonts.inter(
                            fontSize: 14, fontWeight: FontWeight.w700, color: const Color(0xFF1A1A2E)),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: typeBg, borderRadius: BorderRadius.circular(8)),
                        child: Text(typeLabel,
                          style: GoogleFonts.inter(fontSize: 10, fontWeight: FontWeight.w700, color: typeColor)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(children: [
                    const Icon(Icons.person_outline, size: 12, color: Color(0xFF9CA3AF)),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(partner,
                        style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF6B7280)),
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ]),
                  const SizedBox(height: 4),
                  Row(children: [
                    const Icon(Icons.calendar_today_rounded, size: 12, color: Color(0xFF9CA3AF)),
                    const SizedBox(width: 4),
                    Text(dateStr,
                      style: GoogleFonts.inter(fontSize: 12, color: const Color(0xFF6B7280))),
                    if (stage.isNotEmpty) ...[
                      const SizedBox(width: 10),
                      Container(
                        width: 6, height: 6,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: stage.toLowerCase().contains('done')
                              ? const Color(0xFF4CAF50)
                              : stage.toLowerCase().contains('progress')
                                  ? const Color(0xFFFF9800)
                                  : const Color(0xFF2196F3),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(stage,
                        style: GoogleFonts.inter(fontSize: 11, color: const Color(0xFF9CA3AF))),
                    ],
                  ]),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
