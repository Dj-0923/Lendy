import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart' as firebase_auth;
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/equipment_provider.dart';
import 'providers/request_provider.dart';
import 'providers/notification_provider.dart';
import 'theme/app_colors.dart';
import 'screens/splash_screen.dart';
import 'screens/login_screen.dart';
import 'screens/forgot_password_screen.dart';
import 'screens/set_new_password_screen.dart';
import 'screens/main_shell.dart';
import 'widgets/app_notice.dart';
import 'utils/first_launch_store.dart';
import 'utils/phone_notification_service.dart';
import 'utils/session_preference_store.dart';
import 'utils/responsive_layout.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();
final _phoneNotificationService = PhoneNotificationService();
const bool _useFirebaseEmulators = bool.fromEnvironment(
  'USE_FIREBASE_EMULATORS',
);

String _firebaseEmulatorHost() {
  const configuredHost = String.fromEnvironment('FIREBASE_EMULATOR_HOST');
  if (configuredHost.isNotEmpty) return configuredHost;
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
    return '10.0.2.2';
  }
  return '127.0.0.1';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  if (_useFirebaseEmulators) {
    final host = _firebaseEmulatorHost();
    firebase_auth.FirebaseAuth.instance.useAuthEmulator(host, 9099);
    FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  }
  await _phoneNotificationService.initialize(isWeb: kIsWeb);
  final auth = firebase_auth.FirebaseAuth.instance;
  if (_useFirebaseEmulators && auth.currentUser != null) {
    await auth.signOut();
  }
  final firebaseUser = auth.currentUser;
  final showWelcome = await FirstLaunchStore.takeWelcomePage(
    hasExistingAccount: firebaseUser != null,
  );
  if (firebaseUser != null &&
      !await SessionPreferenceStore.shouldKeepSignedIn()) {
    await auth.signOut();
  }
  runApp(SmartClassroomApp(showWelcome: showWelcome));
}

class SmartClassroomApp extends StatelessWidget {
  const SmartClassroomApp({
    super.key,
    this.authProvider,
    this.showWelcome = true,
  });

  final AuthProvider? authProvider;
  final bool showWelcome;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => authProvider ?? AuthProvider()),
        ChangeNotifierProxyProvider<AuthProvider, EquipmentProvider>(
          create: (_) => EquipmentProvider(
            firestore: authProvider == null ? FirebaseFirestore.instance : null,
          ),
          update: (_, auth, equipment) {
            final provider = equipment!;
            final user = auth.currentUser;
            final accountReady = user != null && !user.mustChangePassword;
            if (authProvider == null) {
              provider.updateAuthentication(
                accountReady,
                FirebaseFirestore.instance,
              );
            }
            return provider;
          },
        ),
        ChangeNotifierProxyProvider2<
          AuthProvider,
          EquipmentProvider,
          RequestProvider
        >(
          create: (context) => RequestProvider(
            context.read<EquipmentProvider>(),
            firestore: authProvider == null ? FirebaseFirestore.instance : null,
          ),
          update: (context, auth, equipmentProvider, previous) {
            final user = auth.currentUser;
            final accountReady = user != null && !user.mustChangePassword;
            final provider =
                previous ??
                RequestProvider(
                  equipmentProvider,
                  firestore: authProvider == null
                      ? FirebaseFirestore.instance
                      : null,
                );
            provider
              ..updateEquipmentProvider(equipmentProvider)
              ..updateAuthentication(userId: accountReady ? user.id : null);
            return provider;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, NotificationProvider>(
          create: (_) => NotificationProvider(
            firestore: authProvider == null ? FirebaseFirestore.instance : null,
            messaging: authProvider == null && !kIsWeb && !_useFirebaseEmulators
                ? FirebaseMessaging.instance
                : null,
            phoneNotifications: authProvider == null && !kIsWeb
                ? _phoneNotificationService
                : null,
          ),
          update: (_, auth, notifications) {
            final user = auth.currentUser;
            final accountReady = user != null && !user.mustChangePassword;
            notifications!.updateAuthentication(
              userId: accountReady ? user.id : null,
            );
            return notifications;
          },
        ),
      ],
      child: MaterialApp(
        navigatorKey: _rootNavigatorKey,
        scaffoldMessengerKey: AppNotice.messengerKey,
        title: 'Lendy',
        debugShowCheckedModeBanner: false,
        // See lib/utils/responsive_layout.dart for app-wide responsive sizing
        // and its breakpoints.
        builder: (context, child) => _AuthSessionGuard(
          navigatorKey: _rootNavigatorKey,
          child: ResponsiveAppFrame(child: child ?? const SizedBox.shrink()),
        ),
        theme: ThemeData(
          primaryColor: AppColors.primary,
          scaffoldBackgroundColor: AppColors.background,
          fontFamily: 'Roboto',
          colorScheme: ColorScheme.fromSeed(seedColor: AppColors.primary),
        ),
        initialRoute: '/splash',
        routes: {
          '/splash': (_) => SplashScreen(showWelcome: showWelcome),
          '/forgot-password': (_) => const ForgotPasswordScreen(),
          '/set-new-password': (_) => const SetNewPasswordScreen(),
          '/home': (_) => const MainShell(),
        },
        onGenerateRoute: (settings) {
          if (settings.name == '/login') {
            return loginPageRoute(settings: settings);
          }
          return null;
        },
      ),
    );
  }
}

class _AuthSessionGuard extends StatefulWidget {
  const _AuthSessionGuard({required this.navigatorKey, required this.child});

  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  State<_AuthSessionGuard> createState() => _AuthSessionGuardState();
}

class _AuthSessionGuardState extends State<_AuthSessionGuard> {
  AuthProvider? _auth;
  int _lastRevokedVersion = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final auth = context.read<AuthProvider>();
    if (identical(auth, _auth)) return;
    _auth?.removeListener(_handleAuthChange);
    _auth = auth;
    auth.addListener(_handleAuthChange);
    _handleAuthChange();
  }

  void _handleAuthChange() {
    final auth = _auth;
    if (auth == null || auth.accessRevokedVersion <= _lastRevokedVersion) {
      return;
    }
    _lastRevokedVersion = auth.accessRevokedVersion;
    final message =
        auth.authError?.replaceFirst('Access denied: ', '') ??
        'Your account has been revoked. Contact an administrator.';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/login',
        (_) => false,
      );
      AppNotice.show(
        null,
        message,
        type: AppNoticeType.error,
        title: 'Access denied',
      );
    });
  }

  @override
  void dispose() {
    _auth?.removeListener(_handleAuthChange);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
