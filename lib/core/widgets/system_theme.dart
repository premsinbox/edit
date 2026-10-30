import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

SystemUiOverlayStyle systemStyle(Brightness brightness, Color background) =>
    (brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark)
        .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: background,
          systemNavigationBarDividerColor: Colors.transparent,
          systemNavigationBarIconBrightness:
              brightness == Brightness.dark
                  ? Brightness.light
                  : Brightness.dark,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarContrastEnforced: false,
        );

class SystemTheme extends StatelessWidget {
  const SystemTheme({super.key, required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemStyle(theme.brightness, theme.scaffoldBackgroundColor),
      child: child,
    );
  }
}
