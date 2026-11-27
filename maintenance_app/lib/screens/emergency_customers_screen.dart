import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/odoo_provider.dart';
import 'task_customers_screen.dart';

/// Emergency tab: shows customers from tasks where fs_task_type_id name is "urgent"
class EmergencyCustomersScreen extends StatelessWidget {
  const EmergencyCustomersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<OdooProvider>().emergencyTasks;
    return TaskCustomersScreen(
      title: 'Views',
      filterType: 'emergency',
      tasks: tasks,
    );
  }
}
