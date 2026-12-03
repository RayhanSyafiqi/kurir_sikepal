import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'core/theme/app_theme.dart';
import 'routes/app_routes.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('id_ID', null);
  // Ikon tombol navigasi HP gelap di atas area putih (lihat SystemNavInset)
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    systemNavigationBarColor: Colors.white,
    systemNavigationBarIconBrightness: Brightness.dark,
    systemNavigationBarDividerColor: Colors.transparent,
  ));
  runApp(const SikepalCourierApp());
}

class SikepalCourierApp extends StatelessWidget {
  const SikepalCourierApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Sikepal Kurir',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,

      // ✅ LOCALIZATION
      locale: const Locale('id', 'ID'),
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],

      // Semua halaman, bottom sheet & dialog tidak tertutup tombol navigasi HP
      builder: (context, child) => SystemNavInset(child: child!),

      initialRoute: AppRoutes.splash,
      routes: AppRoutes.routes,
      onGenerateRoute: AppRoutes.onGenerateRoute,
    );
  }
}

/// Android 15+ memaksa tampilan edge-to-edge: konten (termasuk tombol di
/// bottom sheet) tergambar di belakang tombol navigasi HP. Widget ini
/// menyisihkan area tombol navigasi untuk seluruh aplikasi sekaligus, lalu
/// menyesuaikan MediaQuery agar tidak ada jarak ganda (SafeArea yang sudah
/// ada tetap aman) dan tinggi keyboard tetap pas.
class SystemNavInset extends StatelessWidget {
  final Widget child;
  const SystemNavInset({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final nav = mq.viewPadding.bottom;
    if (nav <= 0) return child;
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: EdgeInsets.only(bottom: nav),
        child: MediaQuery(
          data: mq.copyWith(
            padding: mq.padding.copyWith(bottom: 0),
            viewPadding: mq.viewPadding.copyWith(bottom: 0),
            viewInsets: mq.viewInsets.copyWith(
              bottom: math.max(0.0, mq.viewInsets.bottom - nav),
            ),
          ),
          child: child,
        ),
      ),
    );
  }
}
