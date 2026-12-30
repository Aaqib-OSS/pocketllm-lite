import 'package:blorple_shared/app_theme.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'l10n/app_localizations.dart';
import 'phone_control_screen.dart';
import 'settings.dart';

Future<void> main() async {
  // Keeps the unused weights of the icon font out of the app.
  LucideIcons.forceCompileTimeTreeShaking();
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  // Its MIT licence asks to be shipped with the app.
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(
      ['voice-glow (motion of the light while you speak)'],
      await rootBundle.loadString('third_party/voice-glow/LICENSE'),
    );
  });
  final settings = await SharedPreferences.getInstance();
  runApp(
    ProviderScope(
      overrides: [settingsProvider.overrideWithValue(settings)],
      child: const PhoneControlApp(),
    ),
  );
}

class PhoneControlApp extends StatelessWidget {
  const PhoneControlApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        onGenerateTitle: (context) => AppLocalizations.of(context).phoneTitle,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
          value: AppTheme.systemUiOverlayStyle(Theme.of(context).brightness),
          child: child!,
        ),
        home: const PhoneControlScreen(),
      );
}
