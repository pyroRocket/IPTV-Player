import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

import 'device.dart';
import 'models.dart';
import 'storage.dart';
import 'ui/display.dart';
import 'ui/home_screen.dart';
import 'ui/login_screen.dart';
import 'ui/theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  final storage = await Storage.open();
  await Device.init();
  displayScale.value = storage.displayScale;
  runApp(IptvApp(storage: storage));
}

final _nav = GlobalKey<NavigatorState>();

class _BackIntent extends Intent {
  const _BackIntent();
}

class IptvApp extends StatelessWidget {
  const IptvApp({super.key, required this.storage});
  final Storage storage;

  @override
  Widget build(BuildContext context) {
    final last = storage.lastProfile;
    return ValueListenableBuilder<double>(
      valueListenable: displayScale,
      builder: (context, scale, _) => _app(last, scale),
    );
  }

  Widget _app(Profile? last, double scale) {
    return MaterialApp(
      title: 'IPTV Player',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      // TV remotes send "select" for the OK button; treat it like Enter.
      navigatorKey: _nav,
      shortcuts: {
        ...WidgetsApp.defaultShortcuts,
        const SingleActivator(LogicalKeyboardKey.select): const ActivateIntent(),
        // Esc goes back on desktop, like the Back button on a remote.
        const SingleActivator(LogicalKeyboardKey.escape): const _BackIntent(),
      },
      actions: {
        ...WidgetsApp.defaultActions,
        _BackIntent: CallbackAction<_BackIntent>(onInvoke: (_) => _nav.currentState?.maybePop()),
      },
      // Display size setting: scales text, and rows sized with scaled().
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
      home: last != null ? HomeScreen(storage: storage, profile: last) : LoginScreen(storage: storage),
    );
  }
}
