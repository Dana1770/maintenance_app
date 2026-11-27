import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import './odoo_service.dart';
import './timer_service.dart';
enum LoadState { idle, loading, loaded, error }


class OdooState {
  final LoadState tasksState, customersState, sparePartsState, surveyState, requestsState;
  final String? tasksError, customersError, sparePartsError, surveyError, requestsError;
  final List<Map<String, dynamic>> myTasks, periodicTasks, emergencyTasks,
      surveyTasks, sparePartsTasks, customers, equipment, spareParts,
      maintenanceRequests, todayTimesheets;
  final bool   isPortalUser;
  final String debugLastFetch;

  const OdooState({
    this.tasksState      = LoadState.idle,
    this.customersState  = LoadState.idle,
    this.sparePartsState = LoadState.idle,
    this.surveyState     = LoadState.idle,
    this.requestsState   = LoadState.idle,
    this.tasksError, this.customersError, this.sparePartsError,
    this.surveyError, this.requestsError,
    this.myTasks             = const [],
    this.periodicTasks       = const [],
    this.emergencyTasks      = const [],
    this.surveyTasks         = const [],
    this.sparePartsTasks     = const [],
    this.customers           = const [],
    this.equipment           = const [],
    this.spareParts          = const [],
    this.maintenanceRequests = const [],
    this.todayTimesheets     = const [],
    this.isPortalUser   = false,
    this.debugLastFetch = '',
  });

  OdooState copyWith({
    LoadState? tasksState, LoadState? customersState, LoadState? sparePartsState,
    LoadState? surveyState, LoadState? requestsState,
    String? tasksError, String? customersError, String? sparePartsError,
    String? surveyError, String? requestsError,
    List<Map<String, dynamic>>? myTasks, List<Map<String, dynamic>>? periodicTasks,
    List<Map<String, dynamic>>? emergencyTasks, List<Map<String, dynamic>>? surveyTasks,
    List<Map<String, dynamic>>? sparePartsTasks, List<Map<String, dynamic>>? customers,
    List<Map<String, dynamic>>? equipment, List<Map<String, dynamic>>? spareParts,
    List<Map<String, dynamic>>? maintenanceRequests, List<Map<String, dynamic>>? todayTimesheets,
    bool? isPortalUser, String? debugLastFetch,
  }) => OdooState(
    tasksState:      tasksState      ?? this.tasksState,
    customersState:  customersState  ?? this.customersState,
    sparePartsState: sparePartsState ?? this.sparePartsState,
    surveyState:     surveyState     ?? this.surveyState,
    requestsState:   requestsState   ?? this.requestsState,
    tasksError:      tasksError      ?? this.tasksError,
    customersError:  customersError  ?? this.customersError,
    sparePartsError: sparePartsError ?? this.sparePartsError,
    surveyError:     surveyError     ?? this.surveyError,
    requestsError:   requestsError   ?? this.requestsError,
    myTasks:             myTasks             ?? this.myTasks,
    periodicTasks:       periodicTasks       ?? this.periodicTasks,
    emergencyTasks:      emergencyTasks      ?? this.emergencyTasks,
    surveyTasks:         surveyTasks         ?? this.surveyTasks,
    sparePartsTasks:     sparePartsTasks     ?? this.sparePartsTasks,
    customers:           customers           ?? this.customers,
    equipment:           equipment           ?? this.equipment,
    spareParts:          spareParts          ?? this.spareParts,
    maintenanceRequests: maintenanceRequests ?? this.maintenanceRequests,
    todayTimesheets:     todayTimesheets     ?? this.todayTimesheets,
    isPortalUser:    isPortalUser    ?? this.isPortalUser,
    debugLastFetch:  debugLastFetch  ?? this.debugLastFetch,
  );
}


class OdooCubit extends Cubit<OdooState> {
  OdooService? _service;
  int?         _loggedUid;
  Timer?       _refreshTimer;

  OdooCubit() : super(const OdooState());

  OdooService? get service   => _service;
  int?         get loggedUid => _loggedUid;

  List<Map<String, dynamic>> get myTasks            => state.myTasks;
  List<Map<String, dynamic>> get periodicTasks       => state.periodicTasks;
  List<Map<String, dynamic>> get emergencyTasks      => state.emergencyTasks;
  List<Map<String, dynamic>> get surveyTasks         => state.surveyTasks;
  List<Map<String, dynamic>> get sparePartsTasks     => state.sparePartsTasks;
  List<Map<String, dynamic>> get customers           => state.customers;
  List<Map<String, dynamic>> get equipment           => state.equipment;
  List<Map<String, dynamic>> get spareParts          => state.spareParts;
  List<Map<String, dynamic>> get maintenanceRequests => state.maintenanceRequests;
  List<Map<String, dynamic>> get todayTimesheets     => state.todayTimesheets;
  bool      get isPortalUser  => state.isPortalUser;
  String    get debugLastFetch => state.debugLastFetch;
  LoadState get tasksState    => state.tasksState;
  LoadState get customersState => state.customersState;
  LoadState get sparePartsState => state.sparePartsState;
  LoadState get requestsState  => state.requestsState;
  String?   get tasksError     => state.tasksError;
  String?   get customersError => state.customersError;
  String?   get sparePartsError => state.sparePartsError;
  String?   get requestsError  => state.requestsError;

  int get totalTasks => state.myTasks.length;

  int get doneTasks => state.myTasks.where((t) {
    final stage = t['stage_id'];
    if (stage == null || stage == false) return false;
    final name = (stage is List ? stage[1] : stage).toString().toLowerCase();
    return name.contains('done') || name.contains('complet') ||
           name.contains('closed') || name.contains('validated');
  }).length;

  double get todayHoursSpentTimesheetOnly =>
      state.todayTimesheets.fold(0.0, (s, t) => s + (t['unit_amount'] as num? ?? 0).toDouble());

  double get todayHoursSpent {
    final ts    = TimerService.instance;
    final today = DateTime.now();
    double timerHours = 0;
    for (final taskId in state.myTasks.map((t) => t['id'] as int)) {
      if (ts.isStarted(taskId)) {
        final s = ts.startedAt(taskId);
        if (s != null && s.year == today.year && s.month == today.month && s.day == today.day) {
          timerHours += ts.seconds(taskId) / 3600.0;
        }
      }
    }
    return todayHoursSpentTimesheetOnly + timerHours;
  }

  String get responseTimeDisplay {
    final ts    = TimerService.instance;
    final today = DateTime.now();
    for (final task in state.myTasks) {
      final id = task['id'] as int;
      if (ts.isStarted(id) && !ts.isPaused(id)) {
        final s = ts.startedAt(id);
        if (s != null && s.year == today.year && s.month == today.month && s.day == today.day) {
          return ts.display(id);
        }
      }
    }
    final lastSecs = ts.lastVisitSeconds;
    if (lastSecs > 0) {
      final h = lastSecs ~/ 3600, m = (lastSecs % 3600) ~/ 60, s = lastSecs % 60;
      if (h > 0) return m > 0 ? '${h}h ${m}m' : '${h}h';
      if (m > 0) return s > 0 ? '${m}m ${s}s' : '${m}m';
      return '${s}s';
    }
    final mins = (todayHoursSpentTimesheetOnly * 60).round();
    if (mins == 0) return '0m';
    if (mins < 60) return '${mins}m';
    final h = mins ~/ 60, m = mins % 60;
    return m > 0 ? '${h}h ${m}m' : '${h}h';
  }

  List<Map<String, dynamic>> get tasksWorkedToday {
    final Set<int> ids = {};
    for (final t in state.todayTimesheets) {
      final f = t['task_id'];
      if (f is List && f.isNotEmpty) ids.add(f[0] as int);
      else if (f is int) ids.add(f);
    }
    final ts = TimerService.instance;
    final today = DateTime.now();
    for (final task in state.myTasks) {
      final id = task['id'] as int;
      if (ts.isStarted(id)) {
        final s = ts.startedAt(id);
        if (s != null && s.year == today.year && s.month == today.month && s.day == today.day) {
          ids.add(id);
        }
      }
    }
    final result = state.myTasks.where((t) => ids.contains(t['id'] as int)).toList();
    result.sort((a, b) => (b['id'] as int).compareTo(a['id'] as int));
    return result;
  }

  // ── Auth ──────────────────────────────────────────────────────────────────

  Future<int> initAndAuth({
    required String serverUrl,
    required String login,
    required String password,
    String? dbOverride,
  }) async {
    final svc = OdooService(serverUrl);
    await svc.detectDatabase();
    final uid = await svc.authenticate(login: login, password: password, dbOverride: dbOverride);
    _service   = svc;
    _loggedUid = uid;
    _refreshTimer?.cancel();
    _refreshTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_service != null && _loggedUid != null) fetchMyTasks();
    });
    return uid;
  }

  // ── Fetch ─────────────────────────────────────────────────────────────────

  Future<void> fetchMyTasks() async {
    if (_service == null || _loggedUid == null) return;
    emit(state.copyWith(tasksState: LoadState.loading, tasksError: null));
    try {
      final isPortal = await _service!.checkIsPortalUser(_loggedUid!);
      final all      = await _service!.fetchMyTasks(_loggedUid!);


      final visible = all.where(_shouldShowTask).toList();

      final periodic   = visible.where((t) => _isTypeAny(t, ['periodic', 'دوري', 'دورية', 'صيانة دورية'])).toList();
      final emergency  = visible.where((t) => _isTypeAny(t, ['urgent', 'emergency', 'طارئ', 'طوارئ', 'عاجل']) || _isHighPriority(t)).toList();
      final spareParts = visible.where((t) => _isTypeAny(t, ['spare', 'قطع', 'spare parts'])).toList();
      final survey     = visible.where((t) => _isTypeAny(t, ['survey', 'satisfaction', 'استبيان'])).toList();

      emit(state.copyWith(
        tasksState: LoadState.loaded, isPortalUser: isPortal,
        debugLastFetch: 'portal=$isPortal → ${all.length} tasks (${visible.length} visible after recurrence filter)',
        myTasks: visible, periodicTasks: periodic, emergencyTasks: emergency,
        sparePartsTasks: spareParts, surveyTasks: survey,
      ));
    } on OdooException catch (e) {
      emit(state.copyWith(tasksState: LoadState.error, tasksError: e.message));
    } catch (e) {
      emit(state.copyWith(tasksState: LoadState.error, tasksError: e.toString()));
    }
  }

  static bool _shouldShowTask(Map<String, dynamic> t) {
    // ── 1. No planned date → unscheduled → always show ───────────────────────
    final rawPlanned = t['planned_date_begin'];
    if (rawPlanned == null || rawPlanned == false) return true;

    // ── 2. Is task done? ──────────────────────────────────────────────────────
    final stageRaw = t['stage_id'];
    String stageName = '';
    if (stageRaw is List && stageRaw.length > 1) {
      stageName = (stageRaw[1] as String? ?? '').toLowerCase();
    }
    const doneKeywords = ['done', 'complet', 'finish', 'close', 'تنفيذ', 'منجز'];
    final isDone = doneKeywords.any((kw) => stageName.contains(kw))
        || t['is_closed'] == true;

    if (!isDone) return true; // still pending → always show

    // ── 3. Done — check recurrence ───────────────────────────────────────────
    final rawInterval = t['repeat_interval'];
    final repeatUnit  = (t['repeat_unit'] as String? ?? '').toLowerCase().trim();

    final interval = rawInterval is int
        ? rawInterval
        : rawInterval is double
            ? rawInterval.toInt()
            : int.tryParse(rawInterval?.toString() ?? '') ?? 0;

    // No recurrence → hide permanently
    if (interval <= 0 || repeatUnit.isEmpty) return false;

    // ── 4. Calculate next occurrence from planned_date ────────────────────────
    // Logic: next_due = planned_date + (N * interval) where N = 1,2,3...
    // We find the smallest N such that next_due > now, then check if previous
    // occurrence (N-1) has passed — if yes, task is due again.
    try {
      final plannedDate = DateTime.parse(
        rawPlanned.toString().replaceFirst(' ', 'T'),
      ).toUtc();

      final now = DateTime.now().toUtc();

      // Check end date if set
      final rawDeadline = t['date_deadline'];
      DateTime? endDate;
      if (rawDeadline != null && rawDeadline != false) {
        try {
          endDate = DateTime.parse(
            rawDeadline.toString().replaceFirst(' ', 'T'),
          ).toUtc();
        } catch (_) {}
      }

      // Find next occurrence after now
      DateTime nextDue = _addInterval(plannedDate, interval, repeatUnit, 1);

      // If planned date itself is in the future, show task
      if (plannedDate.isAfter(now)) return true;

      // Walk through occurrences to find the current window
      int n = 1;
      while (!nextDue.isAfter(now)) {
        n++;
        nextDue = _addInterval(plannedDate, interval, repeatUnit, n);
        // Safety: don't loop forever
        if (n > 1000) break;
      }

      // nextDue is now the NEXT upcoming occurrence
      // prevDue is the last occurrence that should have happened
      final prevDue = _addInterval(plannedDate, interval, repeatUnit, n - 1);

      // If end date passed, hide permanently
      if (endDate != null && prevDue.isAfter(endDate)) return false;

      // Task is due if prevDue <= now < nextDue
      // (i.e., we're inside the current maintenance window)
      // Since task is done, hide until nextDue arrives
      if (now.isBefore(nextDue)) {
        debugPrint('[Tasks] HIDE "${t['name']}" — next due ${nextDue.toIso8601String().substring(0, 10)}');
        return false;
      }

      debugPrint('[Tasks] SHOW "${t['name']}" — overdue since ${prevDue.toIso8601String().substring(0, 10)}');
      return true;
    } catch (_) {
      return true; // parse error → show (safe default)
    }
  }

  /// Add N * interval to a date using proper calendar arithmetic
  static DateTime _addInterval(DateTime base, int interval, String unit, int n) {
    final total = interval * n;
    switch (unit) {
      case 'day':
        return base.add(Duration(days: total));
      case 'week':
        return base.add(Duration(days: total * 7));
      case 'month':
        int year  = base.year  + (base.month + total - 1) ~/ 12;
        int month = (base.month + total - 1) % 12 + 1;
        int day   = base.day;
        // Clamp day to valid range for month
        final daysInMonth = DateUtils.getDaysInMonth(year, month);
        if (day > daysInMonth) day = daysInMonth;
        return DateTime.utc(year, month, day,
            base.hour, base.minute, base.second);
      case 'year':
        return DateTime.utc(base.year + total, base.month, base.day,
            base.hour, base.minute, base.second);
      default:
        return base.add(Duration(days: total));
    }
  }

  Future<void> fetchCustomers() async {
    if (_service == null) return;
    emit(state.copyWith(customersState: LoadState.loading, customersError: null));
    try {
      final partnerIds = state.myTasks
          .map((t) => t['partner_id'])
          .where((p) => p is List && (p as List).isNotEmpty)
          .map((p) => (p as List)[0] as int)
          .toSet().toList();

      List<Map<String, dynamic>> newCustomers, newEquipment;
      if (partnerIds.isNotEmpty) {
        final r = await Future.wait([
          _service!.fetchPartnersByIds(partnerIds),
          _service!.fetchEquipment().catchError((_) => <Map<String, dynamic>>[]),
        ]);
        newCustomers = r[0]; newEquipment = r[1];
      } else {
        newEquipment = await _service!.fetchEquipment().catchError((_) => <Map<String, dynamic>>[]);
        newCustomers = await _service!.fetchPartners();
      }
      emit(state.copyWith(customersState: LoadState.loaded, customers: newCustomers, equipment: newEquipment));
    } on OdooException catch (e) {
      emit(state.copyWith(customersState: LoadState.error, customersError: e.message));
    } catch (e) {
      emit(state.copyWith(customersState: LoadState.error, customersError: e.toString()));
    }
  }

  Future<List<Map<String, dynamic>>> fetchAllPartners() async {
    if (_service == null) return [];
    return _service!.fetchAllPartnersFromServer();
  }

  // Alias used by urgent_task_screen.dart
  Future<Map<String, dynamic>> createUrgentTask({required int partnerId}) =>
      createEmergencyTask(partnerId: partnerId);

  Future<Map<String, dynamic>> createEmergencyTask({required int partnerId}) async {
    if (_service == null) throw OdooException('Not connected');
    return _service!.createEmergencyTask(partnerId: partnerId);
  }

  Future<void> fetchSpareParts() async {
    if (_service == null) return;
    emit(state.copyWith(sparePartsState: LoadState.loading, sparePartsError: null));
    try {
      var parts = await _service!.fetchProductsViaFSM();
      if (parts.isEmpty) parts = await _service!.fetchFieldServiceProducts();
      if (parts.isEmpty) parts = await _service!.fetchAllProducts();
      emit(state.copyWith(sparePartsState: LoadState.loaded, spareParts: parts));
    } on OdooException catch (e) {
      emit(state.copyWith(sparePartsState: LoadState.error, sparePartsError: e.message));
    } catch (e) {
      emit(state.copyWith(sparePartsState: LoadState.error, sparePartsError: e.toString()));
    }
  }

  Future<void> fetchTodayTimesheets() async {
    if (_service == null || _loggedUid == null) return;
    try {
      emit(state.copyWith(todayTimesheets: await _service!.fetchTodayTimesheets(_loggedUid!)));
    } catch (_) {
      emit(state.copyWith(todayTimesheets: []));
    }
  }

  Future<void> fetchRequests() async {
    if (_service == null) return;
    emit(state.copyWith(requestsState: LoadState.loading, requestsError: null));
    try {
      final reqs = await _service!.fetchMaintenanceRequests();
      emit(state.copyWith(requestsState: LoadState.loaded, maintenanceRequests: reqs));
    } on OdooException catch (e) {
      emit(state.copyWith(requestsState: LoadState.error, requestsError: e.message));
    } catch (e) {
      emit(state.copyWith(requestsState: LoadState.error, requestsError: e.toString()));
    }
  }

  Future<void> fetchAll() async {
    await fetchMyTasks();
    await fetchCustomers();
    await Future.wait([fetchSpareParts(), fetchTodayTimesheets(), fetchRequests()]);
  }

  void reset() {
    _refreshTimer?.cancel();
    _refreshTimer = null;
    _service      = null;
    _loggedUid    = null;
    emit(const OdooState());
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  String _typeName(Map<String, dynamic> t) {
    final type = t['fs_task_type_id'];
    if (type == null || type == false) return '';
    return (type is List ? type[1] : type).toString();
  }

  bool _isTypeAny(Map<String, dynamic> t, List<String> keywords) {
    final name = _typeName(t).toLowerCase();
    if (name.isEmpty) return false;
    return keywords.any((kw) => name.contains(kw.toLowerCase()));
  }

  bool _isHighPriority(Map<String, dynamic> t) => t['priority']?.toString() == '1';

  @override
  Future<void> close() {
    _refreshTimer?.cancel();
    return super.close();
  }
}
