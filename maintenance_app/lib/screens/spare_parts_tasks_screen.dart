import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/odoo_provider.dart';
import 'task_customers_screen.dart';

/// Spare Parts entry point — shows only tasks with type "spare parts" from Odoo.
class SparePartsTasksScreen extends StatelessWidget {
  const SparePartsTasksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tasks = context.watch<OdooProvider>().sparePartsTasks;
    return TaskCustomersScreen(
      title      : 'Views',
      filterType : 'spare_parts',
      tasks      : tasks,
    );
  }
}
