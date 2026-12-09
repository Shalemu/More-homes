import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'config/app_routes.dart';
import 'core/network/api_client.dart';
import 'core/updates/update_guard.dart';
import 'l10n/app_localizations.dart';
import 'providers/auth_providers.dart';
import 'providers/feedback_provider.dart';
import 'providers/language_provider.dart';
import 'providers/payment_provider.dart';
import 'providers/property_provider.dart';
import 'theme/app_theme.dart';
import 'view/home_screen.dart';
import 'view/invoices_screen.dart';
import 'view/login_screen.dart';
import 'view/plans_screen.dart';
import 'view/register_screen.dart';
import 'view/splash_screen.dart';

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final authProvider = AuthProvider();
  await authProvider.loadUserFromPrefs();

  final api = ApiClient.instance;
  authProvider.attachTo(api);

  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  runApp(MyApp(authProvider: authProvider));
}

class MyApp extends StatelessWidget {
  const MyApp({super.key, required this.authProvider});

  final AuthProvider authProvider;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: authProvider),
        ChangeNotifierProvider(create: (_) => PropertyProvider()),
        ChangeNotifierProvider(create: (_) => FeedbackProvider()),
        ChangeNotifierProvider(create: (_) => PaymentProvider()),
        ChangeNotifierProvider(create: (_) => LanguageProvider()),
      ],
      child: const AppRoot(),
    );
  }
}

class AppRoot extends StatefulWidget {
  const AppRoot({super.key});

  @override
  State<AppRoot> createState() => _AppRootState();
}

class _AppRootState extends State<AppRoot> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final navigator = navigatorKey.currentState;
    if (state == AppLifecycleState.resumed && navigator != null) UpdateGuard.onResume(navigator);
  }

  @override
  Widget build(BuildContext context) {
    final lang = context.watch<LanguageProvider>();

    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'More Homes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      locale: lang.locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashScreen(),
      routes: {
        AppRoutes.login: (_) => const LoginScreen(),
        AppRoutes.registration: (_) => const RegisterScreen(),
        AppRoutes.home: (_) => const HomeScreen(),
        AppRoutes.plans: (_) => const PlansScreen(),
        AppRoutes.invoices: (_) => const InvoicesScreen(),
      },
    );
  }
}

bool _signingOut = false;

/// Clears every user-scoped cache and returns to the login screen.
/// Re-entrant calls (e.g. the shell reacting to the session being cleared)
/// are ignored.
Future<void> signOut(BuildContext context, {bool callServer = true}) async {
  if (_signingOut) return;
  _signingOut = true;
  try {
    final auth = context.read<AuthProvider>();
    context.read<PropertyProvider>().clear();
    context.read<FeedbackProvider>().clear();
    context.read<PaymentProvider>().clear();
    if (callServer) {
      await auth.logout();
    } else {
      await auth.clearSession();
    }
    navigatorKey.currentState?.pushNamedAndRemoveUntil(AppRoutes.login, (_) => false);
  } finally {
    _signingOut = false;
  }
}
