import 'package:flutter/material.dart';
import './task_customers_screen.dart';

class EmergencyCustomersScreen extends StatelessWidget {
  const EmergencyCustomersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const TaskCustomersScreen(
      title: 'Views',
      filterType: 'emergency',
    );
  }
}
