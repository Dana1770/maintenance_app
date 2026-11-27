import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/odoo_provider.dart';
import 'task_customers_screen.dart';

/// Periodic tab: shows customers from tasks where fs_task_type_id name contains "periodic"
class PeriodicCustomersScreen extends StatelessWidget {
  const PeriodicCustomersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<OdooProvider>().periodicTasks;
    return TaskCustomersScreen(
      title: 'Views',
      filterType: 'periodic',
      tasks: tasks,
    );
  }
}
