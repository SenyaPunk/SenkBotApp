

import 'package:flutter/material.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Text(
        'Раздел Статистика в разработке',
        style: TextStyle(fontSize: 24, color: Colors.white),
      ),
    );
  }
}