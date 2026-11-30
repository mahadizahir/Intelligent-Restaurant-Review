import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AppLogoHeader extends StatelessWidget {
  const AppLogoHeader({super.key, required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
            color: AppColors.primary, borderRadius: BorderRadius.circular(24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.restaurant_rounded,
                color: AppColors.accent, size: 30),
            const SizedBox(height: 12),
            const Text('Restaurant Review',
                style: TextStyle(color: AppColors.white)),
            const SizedBox(height: 6),
            Text(title,
                style: Theme.of(context)
                    .textTheme
                    .headlineLarge
                    ?.copyWith(color: AppColors.white)),
          ],
        ),
      );
}
