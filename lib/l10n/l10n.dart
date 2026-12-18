import 'dart:ui';

import 'app_localizations.dart';

export 'app_localizations.dart';

L? _l;
List<Locale>? _for;

/// Tsom's strings in the phone's language, or English when Tsom doesn't
/// have it: the language the app picks too. For code with no BuildContext,
/// such as notifications, the stage data and the format helpers; widgets
/// use `L.of(context)`.
L get deviceL {
  final locales = PlatformDispatcher.instance.locales;
  if (_l != null && identical(locales, _for)) return _l!;
  _for = locales;
  return _l = lookupL(
    locales.firstWhere(
      L.delegate.isSupported,
      orElse: () => const Locale('en'),
    ),
  );
}
