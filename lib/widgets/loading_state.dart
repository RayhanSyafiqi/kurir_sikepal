import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 64,
        height: 64,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: AppColors.softShadow,
        ),
        child: const CircularProgressIndicator(
          strokeWidth: 3,
          strokeCap: StrokeCap.round,
          color: AppColors.accent,
        ),
      ),
    );
  }
}
