import 'package:flutter/material.dart';
import './task_customers_screen.dart';

class PeriodicCustomersScreen extends StatelessWidget {
  const PeriodicCustomersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TaskCustomersScreen(
      title: 'Views',
      filterType: 'periodic',
    );
  }
}
