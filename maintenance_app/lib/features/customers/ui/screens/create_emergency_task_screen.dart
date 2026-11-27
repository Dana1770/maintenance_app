import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/shared_widgets/app_nav_bar.dart';
import '../../../../core/di/odoo_cubit.dart';
import '../../../../core/di/odoo_service.dart';
import '../../../auth/logic/language_cubit.dart';
import '../../../maintenance/ui/screens/maintenance_screen.dart';

class CreateEmergencyTaskScreen extends StatefulWidget {
  const CreateEmergencyTaskScreen({super.key});
  @override
  State<CreateEmergencyTaskScreen> createState() =>
      _CreateEmergencyTaskScreenState();
}

class _CreateEmergencyTaskScreenState
    extends State<CreateEmergencyTaskScreen> {
  final _searchCtrl = TextEditingController();
  String  _search   = '';
  bool    _loading  = false;
  bool    _creating = false;
  String? _error;
  List<Map<String, dynamic>> _customers = [];

  @override
  void dispose() { _searchCtrl.dispose(); super.dispose(); }

  List<Map<String, dynamic>> get _filtered {
    if (_search.isEmpty) return _customers;
    final q = _search.toLowerCase();
    return _customers.where((c) =>
        (c['name'] ?? '').toString().toLowerCase().contains(q) ||
        (c['city'] ?? '').toString().toLowerCase().contains(q)
    ).toList();
  }

  // ── Load customers via bottom sheet ──────────────────────────────────────
  Future<void> _openPicker() async {
    // Load customers first if not loaded
    if (_customers.isEmpty && !_loading) {
      setState(() { _loading = true; _error = null; });
      try {
        final list = await context.read<OdooCubit>().fetchAllPartners();
        if (mounted) setState(() { _customers = list; _loading = false; });
      } catch (e) {
        if (mounted) setState(() { _loading = false; _error = e.toString(); });
        return;
      }
    }

    if (!mounted) return;

    // Show picker
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CustomerPickerSheet(
        customers: _filtered,
        searchCtrl: _searchCtrl,
        search: _search,
        onSearchChanged: (v) => setState(() => _search = v),
        onPick: _createTask,
        creating: _creating,
        isAr: context.read<LanguageCubit>().state.locale.languageCode == 'ar',
      ),
    );
  }

  Future<void> _createTask(Map<String, dynamic> customer) async {
    Navigator.pop(context); // close sheet first
    setState(() { _creating = true; _error = null; });
    try {
      final odoo = context.read<OdooCubit>();
      final task = await odoo.createEmergencyTask(
          partnerId: customer['id'] as int);
      if (!mounted) return;
      odoo.fetchMyTasks();
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => MaintenanceScreen(task: task)));
    } on OdooException catch (e) {
      if (mounted) setState(() { _creating = false; _error = e.message; });
    } catch (e) {
      if (mounted) setState(() { _creating = false; _error = e.toString(); });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageCubit>();
    final isAr = lang.state.locale.languageCode == 'ar';

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Scaffold(
        backgroundColor: const Color(0xFFF5F6FA),
        appBar: AppNavBar(
          title: isAr ? 'حالة طارئة' : 'Emergency Task',
          backgroundColor: const Color(0xFFF5F6FA),
        ),

        // ── Body: empty state ─────────────────────────────────────────
        body: SafeArea(
          top: false,
          child: _creating
              ? Center(child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Color(0xFFE53935)),
                    const SizedBox(height: 16),
                    Text(
                      isAr ? 'جاري إنشاء المهمة...' : 'Creating task...',
                      style: GoogleFonts.inter(
                          fontSize: 14, color: const Color(0xFF6B7280))),
                  ],
                ))
              : Center(child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80, height: 80,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFE5E5),
                        borderRadius: BorderRadius.circular(24)),
                      child: const Icon(Icons.emergency_rounded,
                          color: Color(0xFFE53935), size: 40)),
                    const SizedBox(height: 20),
                    Text(
                      isAr ? 'إنشاء حالة طارئة' : 'Create Emergency Task',
                      style: GoogleFonts.inter(
                          fontSize: 20, fontWeight: FontWeight.w800,
                          color: const Color(0xFF1A1A2E))),
                    const SizedBox(height: 8),
                    Text(
                      isAr
                          ? 'اضغط الزرار لاختيار العميل\nوسيتم إنشاء المهمة فوراً'
                          : 'Tap the button to select a customer\nand create the task immediately',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                          fontSize: 13, color: const Color(0xFF6B7280))),
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 32),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFEF2F2),
                          borderRadius: BorderRadius.circular(12)),
                        child: Text(_error!,
                          textAlign: TextAlign.center,
                          style: GoogleFonts.inter(
                              fontSize: 12, color: const Color(0xFFEF4444))),
                      ),
                    ],
                  ],
                )),
        ),

        // ── FAB ───────────────────────────────────────────────────────
        floatingActionButton: _creating
            ? null
            : FloatingActionButton(
                onPressed: _loading ? null : _openPicker,
                backgroundColor: const Color(0xFFE53935),
                child: _loading
                    ? const SizedBox(
                        width: 22, height: 22,
                        child: CircularProgressIndicator(
                            color: Colors.white, strokeWidth: 2.5))
                    : const Icon(Icons.add, color: Colors.white, size: 28),
              ),
        floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      ),
    );
  }
}

// ── Customer picker bottom sheet ──────────────────────────────────────────────
class _CustomerPickerSheet extends StatefulWidget {
  final List<Map<String, dynamic>> customers;
  final TextEditingController searchCtrl;
  final String search;
  final ValueChanged<String> onSearchChanged;
  final Future<void> Function(Map<String, dynamic>) onPick;
  final bool creating;
  final bool isAr;

  const _CustomerPickerSheet({
    required this.customers,
    required this.searchCtrl,
    required this.search,
    required this.onSearchChanged,
    required this.onPick,
    required this.creating,
    required this.isAr,
  });

  @override
  State<_CustomerPickerSheet> createState() => _CustomerPickerSheetState();
}

class _CustomerPickerSheetState extends State<_CustomerPickerSheet> {
  String _localSearch = '';

  List<Map<String, dynamic>> get _filtered {
    if (_localSearch.isEmpty) return widget.customers;
    final q = _localSearch.toLowerCase();
    return widget.customers.where((c) =>
        (c['name'] ?? '').toString().toLowerCase().contains(q) ||
        (c['city'] ?? '').toString().toLowerCase().contains(q)
    ).toList();
  }

  @override
  Widget build(BuildContext context) {
    final mq   = MediaQuery.of(context);
    final list = _filtered;
    final isAr = widget.isAr;

    return Directionality(
      textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
      child: Container(
        height: mq.size.height * 0.85,
        decoration: const BoxDecoration(
          color: Color(0xFFF5F6FA),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
        child: Column(children: [

          // Handle
          const SizedBox(height: 10),
          Container(width: 40, height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFFD1D5DB),
              borderRadius: BorderRadius.circular(2))),
          const SizedBox(height: 14),

          // Title
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(children: [
              Text(
                isAr ? 'اختر العميل' : 'Select Customer',
                style: GoogleFonts.inter(
                    fontSize: 18, fontWeight: FontWeight.w800,
                    color: const Color(0xFF1A1A2E))),
              const Spacer(),
              Text('${list.length}',
                style: GoogleFonts.inter(
                    fontSize: 13, color: const Color(0xFF9CA3AF))),
            ]),
          ),
          const SizedBox(height: 12),

          // Search
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              height: 46,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFE5E7EB))),
              child: TextField(
                autofocus: true,
                onChanged: (v) => setState(() => _localSearch = v),
                decoration: InputDecoration(
                  hintText: isAr ? 'ابحث عن عميل...' : 'Search customer...',
                  hintStyle: GoogleFonts.inter(
                      fontSize: 13, color: const Color(0xFF9CA3AF)),
                  prefixIcon: const Icon(Icons.search,
                      size: 20, color: Color(0xFF9CA3AF)),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(vertical: 14)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),

          // List
          Expanded(
            child: list.isEmpty
                ? Center(child: Text(
                    isAr ? 'لا يوجد عملاء' : 'No customers found',
                    style: GoogleFonts.inter(color: const Color(0xFF9CA3AF))))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    itemCount: list.length,
                    itemBuilder: (_, i) {
                      final c    = list[i];
                      final name = c['name']?.toString() ?? '';
                      final city = c['city']?.toString() ?? '';
                      final init = name.isNotEmpty
                          ? name.substring(0, 1).toUpperCase() : '?';
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Material(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => widget.onPick(c),
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Row(children: [
                                Container(
                                  width: 42, height: 42,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primary.withOpacity(0.1),
                                    shape: BoxShape.circle),
                                  child: Center(child: Text(init,
                                    style: GoogleFonts.inter(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primary)))),
                                const SizedBox(width: 12),
                                Expanded(child: Column(
                                  crossAxisAlignment: isAr
                                      ? CrossAxisAlignment.end
                                      : CrossAxisAlignment.start,
                                  children: [
                                    Text(name, style: GoogleFonts.inter(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF1A1A2E))),
                                    if (city.isNotEmpty && city != 'false')
                                      Text(city, style: GoogleFonts.inter(
                                        fontSize: 12,
                                        color: const Color(0xFF9CA3AF))),
                                  ])),
                                const Icon(Icons.arrow_forward_ios_rounded,
                                    size: 14, color: Color(0xFFD1D5DB)),
                              ]),
                            ),
                          ),
                        ),
                      );
                    }),
          ),
          SizedBox(height: mq.padding.bottom + 8),
        ]),
      ),
    );
  }
}
