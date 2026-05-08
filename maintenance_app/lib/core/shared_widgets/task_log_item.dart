import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../features/maintenance/ui/screens/maintenance_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Status helpers  (reusable across screens)
// ─────────────────────────────────────────────────────────────────────────────

String taskStatusKey(Map<String, dynamic> task) {
  final stageRaw = (task['stage_id'] is List &&
      (task['stage_id'] as List).length > 1)
      ? (task['stage_id'] as List)[1].toString().toLowerCase()
      : 'scheduled';
  if (stageRaw.contains('done') || stageRaw.contains('complete')) return 'done';
  if (stageRaw.contains('progress') || stageRaw.contains('start'))  return 'in_progress';
  return 'scheduled';
}

// Status badge color:
//   طارئ  → gold   0xFFD4A843  ← ذهبي مش أورنج
//   دوري  → blue   0xFF2196F3
//   مجدول → blue   0xFF2196F3
//   done  → green  0xFF4CAF50
Color taskStatusColor(String key) {
  switch (key) {
    case 'done':        return const Color(0xFF4CAF50);
    case 'in_progress': return const Color(0xFFD4A843); // ذهبي
    default:            return const Color(0xFF2196F3);
  }
}

// Side bar color:
//   urgent/emergency → gold   #D4A843  ← ذهبي مش أورنج
//   periodic/دوري   → blue   #2196F3
//   done             → green  #4CAF50
//   scheduled        → blue   #2196F3
Color taskSideBarColor(Map<String, dynamic> task) {
  final typeRaw  = task['fs_task_type_id'];
  final typeName = (typeRaw is List && typeRaw.length > 1)
      ? typeRaw[1].toString().toLowerCase()
      : '';
  if (typeName.contains('urgent') || typeName.contains('emergency') ||
      typeName.contains('طارئ')  || typeName.contains('طوارئ')) {
    return const Color(0xFFD4A843); // ذهبي
  }
  final key = taskStatusKey(task);
  return taskStatusColor(key);
}

String taskStatusLabel(String key, bool isAr) {
  if (isAr) {
    switch (key) {
      case 'done':        return 'مكتمل';
      case 'in_progress': return 'جاري';
      default:            return 'مجدول';
    }
  } else {
    switch (key) {
      case 'done':        return 'Done';
      case 'in_progress': return 'In Progress';
      default:            return 'Scheduled';
    }
  }
}

// Badge label from task type name — translated
String taskBadgeLabel(Map<String, dynamic> task, bool isAr) {
  final typeRaw  = task['fs_task_type_id'];
  final typeName = (typeRaw is List && typeRaw.length > 1)
      ? typeRaw[1].toString()
      : '';
  if (typeName.isEmpty) return taskStatusLabel(taskStatusKey(task), isAr);

  final lower = typeName.toLowerCase();
  final isUrgent   = lower.contains('urgent') || lower.contains('emergency') ||
                     lower.contains('طارئ')   || lower.contains('طوارئ');
  final isPeriodic = lower.contains('periodic') || lower.contains('دوري') ||
                     lower.contains('دورية');

  if (isUrgent)   return isAr ? 'طارئ'      : 'Urgent';
  if (isPeriodic) return isAr ? 'دوري'      : 'Periodic';

  // fallback: return as-is (could be a custom type name)
  return typeName;
}

Color taskBadgeColor(Map<String, dynamic> task) {
  final typeRaw  = task['fs_task_type_id'];
  final typeName = (typeRaw is List && typeRaw.length > 1)
      ? typeRaw[1].toString().toLowerCase()
      : '';
  if (typeName.contains('urgent') || typeName.contains('emergency') ||
      typeName.contains('طارئ')  || typeName.contains('طوارئ')) {
    return const Color(0xFFD4A843); // ذهبي
  }
  if (typeName.contains('periodic') || typeName.contains('دوري') ||
      typeName.contains('دورية')) {
    return const Color(0xFF2196F3);
  }
  return taskStatusColor(taskStatusKey(task));
}

// ─────────────────────────────────────────────────────────────────────────────
//  TaskLogItem  – reusable card
//
//  RTL Layout:
//  ┌─────────────────────────────────────────┬──────────┬──┐
//  │  < صيانة المصعد الرئيسي               │  09:00  │▌ │
//  │    [طارئ]  📍 المبنى A               │   ص     │  │
//  └─────────────────────────────────────────┴──────────┴──┘
//   ↑ arrow left           time right   bar on far right ↑
//
//  LTR Layout:
//  ┌──┬──────────┬─────────────────────────────────────┐
//  │▌ │  09:00  │  Main Elevator Maintenance        >  │
//  │  │   AM    │  [urgent]  📍 Building A             │
//  └──┴──────────┴─────────────────────────────────────┘
// ─────────────────────────────────────────────────────────────────────────────

class TaskLogItem extends StatelessWidget {
  final Map<String, dynamic> task;
  final bool isAr;
  final String unknownCustomerLabel;

  const TaskLogItem({
    super.key,
    required this.task,
    required this.isAr,
    this.unknownCustomerLabel = 'Unknown',
  });

  @override
  Widget build(BuildContext context) {
    final name = task['name'] as String? ?? (isAr ? 'مهمة' : 'Task');

    final partner = (task['partner_id'] is List &&
        (task['partner_id'] as List).length > 1)
        ? (task['partner_id'] as List)[1].toString()
        : unknownCustomerLabel;

    final location = (task['location'] as String?)?.isNotEmpty == true
        ? task['location'] as String
        : partner;

    final barColor   = taskSideBarColor(task);
    final badgeLabel = taskBadgeLabel(task, isAr);
    final badgeColor = taskBadgeColor(task);

    // Time
    String timeStr = '--:--';
    final planned  = task['planned_date'] ?? task['date_deadline'];
    if (planned != null && planned.toString().length >= 16) {
      try {
        final dt = DateTime.parse(planned.toString());
        timeStr  = '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
      } catch (_) {}
    }
    final hour = int.tryParse(timeStr.split(':').first) ?? 0;
    final amPm = isAr ? (hour < 12 ? 'ص' : 'م') : (hour < 12 ? 'AM' : 'PM');

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MaintenanceScreen(
            task         : task,
            maintenanceId: '#${task['id'] ?? 0}',
            customerName : partner,
            location     : location,
          ),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color     : Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset    : const Offset(0, 2),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: IntrinsicHeight(
            child: Row(
              children: [
                _colorBar(barColor),
                _timeCol(timeStr, amPm),
                _infoCol(name, badgeLabel, badgeColor, location),
                _arrow(),
              ],
            ),
          ),
        ),
      ),
      ),
    );
  }

  // ─── helpers — all direction-aware via Directionality ───────────────────

  Widget _colorBar(Color color) => Container(width: 5, color: color);

  Widget _timeCol(String timeStr, String amPm) => Container(
    width: 72,
    padding: const EdgeInsets.symmetric(vertical: 18),
    color: Colors.white,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(timeStr,
            style: GoogleFonts.inter(
                fontSize: 15, fontWeight: FontWeight.w800,
                color: const Color(0xFF1A1A2E))),
        Text(amPm,
            style: _style(fontSize: 11, color: const Color(0xFF6B7280))),
      ],
    ),
  );

  Widget _infoCol(String name, String badge, Color badgeColor, String loc) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(name,
                  textAlign: TextAlign.start,
                  style: _style(fontSize: 14, fontWeight: FontWeight.w700,
                      color: const Color(0xFF1A1A2E)),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: badgeColor.withOpacity(0.13),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(badge,
                        style: _style(fontSize: 11, fontWeight: FontWeight.w600,
                            color: badgeColor)),
                  ),
                  const SizedBox(width: 8),
                  const Icon(Icons.location_on_outlined,
                      size: 12, color: Color(0xFF9CA3AF)),
                  const SizedBox(width: 2),
                  Flexible(
                    child: Text(loc,
                        style: _style(fontSize: 11, color: const Color(0xFF9CA3AF)),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _arrow() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: const Icon(
      Icons.chevron_right,
      color: Color(0xFFD1D5DB),
      size: 20,
    ),
  );

  TextStyle _style({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w400,
    Color color = const Color(0xFF1A1A2E),
  }) =>
      isAr
          ? TextStyle(fontFamily: 'Cairo', fontSize: fontSize,
          fontWeight: fontWeight, color: color)
          : GoogleFonts.inter(fontSize: fontSize,
          fontWeight: fontWeight, color: color);
}