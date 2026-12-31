import 'package:flutter/material.dart';

import 'logic.dart';

/// A cover that tries each address in turn, then falls back to the game's first letter.
class Cover extends StatelessWidget {
  const Cover(this.urls, this.name, {this.width, this.height, this.radius = 6, super.key});
  final List<String> urls;
  final String name;
  final double? width, height;
  final double radius;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(child: ClipRRect(borderRadius: BorderRadius.circular(radius), child: SizedBox(width: width, height: height, child: _from(0))));

  Widget _from(int i) => i >= urls.length
      ? ColoredBox(
          color: Shade.line,
          child: Center(child: Text(name.isEmpty ? '' : name[0].toUpperCase(), style: TextStyle(color: Shade.soft, fontWeight: FontWeight.w800, fontSize: (width ?? 200) * 0.4))))
      : Image.network(urls[i], fit: BoxFit.cover, alignment: Alignment.topCenter, width: double.infinity, height: double.infinity, gaplessPlayback: true, errorBuilder: (_, _, _) => _from(i + 1));
}

/// Bottle green like a snooker table, with one warm lamp over it. The covers bring the rest of the colour.
abstract final class Shade {
  static const room = Color(0xFF10201B), raised = Color(0xFF1B302A), line = Color(0xFF35504A);
  static const text = Color(0xFFF6F1E4), soft = Color(0xFFB4C4BA), lamp = Color(0xFFF7B733);
  static const buy = Color(0xFFB9EE7C), wait = Color(0xFFFFB08A), skip = Color(0xFFB4C4BA);
}

extension CallLook on Call {
  Color get color => switch (this) { Call.buy => Shade.buy, Call.wait => Shade.wait, Call.skip => Shade.skip };
  String get word => switch (this) { Call.buy => 'Buy', Call.wait => 'Wait', Call.skip => 'Skip' };
}

ThemeData theme() {
  final scheme = ColorScheme.fromSeed(seedColor: Shade.lamp, brightness: Brightness.dark).copyWith(
      surface: Shade.room, onSurface: Shade.text, onSurfaceVariant: Shade.soft, primary: Shade.lamp, onPrimary: Shade.room,
      secondaryContainer: Shade.line, onSecondaryContainer: Shade.text, surfaceContainerLow: Shade.raised, outline: Shade.line, outlineVariant: Shade.line);
  final base = ThemeData(colorScheme: scheme, fontFamily: 'Bricolage', scaffoldBackgroundColor: Shade.room);
  return base.copyWith(
    textTheme: base.textTheme.copyWith(
      headlineMedium: base.textTheme.headlineMedium!.copyWith(fontWeight: FontWeight.w700, height: 1.1),
      titleLarge: base.textTheme.titleLarge!.copyWith(fontWeight: FontWeight.w700),
      titleMedium: base.textTheme.titleMedium!.copyWith(fontWeight: FontWeight.w600, fontSize: 17),
      bodyMedium: base.textTheme.bodyMedium!.copyWith(fontSize: 15, height: 1.4),
    ),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: Shade.raised, indicatorColor: Shade.line),
    dialogTheme: const DialogThemeData(backgroundColor: Shade.raised),
    bottomSheetTheme: const BottomSheetThemeData(backgroundColor: Shade.raised, showDragHandle: true),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(minimumSize: const Size(48, 48))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48), foregroundColor: Shade.text)),
  );
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
String day(DateTime d) => '${d.day} ${_months[d.month - 1]}';
