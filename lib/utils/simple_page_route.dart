import 'package:flutter/material.dart';

Route<T> simpleFadeRoute<T>(WidgetBuilder builder) {
  const duration = Duration(milliseconds: 180);

  return PageRouteBuilder<T>(
    transitionDuration: duration,
    reverseTransitionDuration: duration,
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (context, animation, _, child) =>
        FadeTransition(opacity: animation, child: child),
  );
}

Route<T> simpleNoTransitionRoute<T>(WidgetBuilder builder) {
  return PageRouteBuilder<T>(
    transitionDuration: Duration.zero,
    reverseTransitionDuration: Duration.zero,
    pageBuilder: (context, _, _) => builder(context),
    transitionsBuilder: (_, _, _, child) => child,
  );
}
