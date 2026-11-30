import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'data/app_state.dart';
import 'theme/app_colors.dart';
import 'screens/auth/register_screen.dart';

void main() {
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Intelligent Restaurant Review System',
      debugShowCheckedModeBanner: false,
      theme: AppColors.theme(),
      home: const RegisterScreen(),
    );
  }
}
