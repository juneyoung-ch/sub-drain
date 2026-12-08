import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

const tossBlue = Color(0xFF3182F6);
const tossBackground = Color(0xFFF2F4F6);
const tossText = Color(0xFF191F28);
const tossCaption = Color(0xFF8B95A1);
const tossDivider = Color(0xFFE5E8EB);

ThemeData tossTheme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: tossBlue).copyWith(
    primary: tossBlue, surface: Colors.white, onSurface: tossText,
  ),
  scaffoldBackgroundColor: tossBackground,
  textTheme: ThemeData.light().textTheme.apply(bodyColor: tossText, displayColor: tossText),
  appBarTheme: const AppBarTheme(
    backgroundColor: tossBackground, foregroundColor: tossText,
    elevation: 0, scrolledUnderElevation: 0, surfaceTintColor: Colors.transparent,
  ),
  cardTheme: CardThemeData(
    color: Colors.white, surfaceTintColor: Colors.transparent, elevation: 0,
    margin: const EdgeInsets.only(bottom: 14),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
  ),
  dividerTheme: const DividerThemeData(color: tossDivider, thickness: 1, space: 24),
  listTileTheme: const ListTileThemeData(
    textColor: tossText, iconColor: tossBlue,
    subtitleTextStyle: TextStyle(color: tossCaption, height: 1.5),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true, fillColor: Colors.white,
    contentPadding: const EdgeInsets.all(20),
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
    focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: tossBlue)),
  ),
);

/// Pointer feedback is immediate. The tap recognizer arbitrates with scrolling,
/// nested buttons and long drags before executing the action.
class TossBounceButton extends StatefulWidget {
  const TossBounceButton({super.key, required this.child, this.onTap, this.semanticLabel});
  final Widget child;
  final VoidCallback? onTap;
  final String? semanticLabel;
  @override
  State<TossBounceButton> createState() => _TossBounceButtonState();
}

class _TossBounceButtonState extends State<TossBounceButton> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, value: 1, lowerBound: 0.9, upperBound: 1.1);
  int? pointer;
  Offset? down;
  bool reduced = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduced = MediaQuery.disableAnimationsOf(context);
    if (reduced) controller.value = 1;
  }
  void restore() {
    pointer = null;
    down = null;
    if (reduced) { controller.value = 1; return; }
    controller.animateTo(1, duration: const Duration(milliseconds: 200), curve: Curves.easeOutBack);
  }
  void runAction() {
    if (widget.onTap == null) return;
    if (!reduced) HapticFeedback.lightImpact();
    widget.onTap!();
  }
  @override
  void didUpdateWidget(covariant TossBounceButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.onTap == null) restore();
  }
  @override
  void dispose() { controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      button: enabled, enabled: enabled, label: widget.semanticLabel,
      onTap: enabled ? runAction : null,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: {ActivateIntent: CallbackAction<ActivateIntent>(onInvoke: (_) { runAction(); return null; })},
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: enabled ? {
            TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
              () => TapGestureRecognizer(),
              (recognizer) => recognizer..onTap = runAction..onTapCancel = restore,
            ),
          } : const {},
          child: Listener(
            behavior: HitTestBehavior.opaque,
            onPointerDown: enabled ? (event) {
              if (pointer != null || event.buttons != kPrimaryButton) return;
              pointer = event.pointer;
              down = event.position;
              if (!reduced) controller.animateTo(.96, duration: const Duration(milliseconds: 100), curve: Curves.easeOutCubic);
            } : null,
            onPointerMove: (event) {
              if (event.pointer == pointer && down != null &&
                  (event.position - down!).distance > kTouchSlop) { restore(); }
            },
            onPointerUp: (event) { if (pointer == event.pointer) { restore(); } },
            onPointerCancel: (event) { if (pointer == event.pointer) { restore(); } },
            child: ScaleTransition(scale: controller, child: widget.child),
          ),
        ),
      ),
    );
  }
}

class TossSheetHandle extends StatelessWidget {
  const TossSheetHandle({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Center(child: Container(
      width: 40, height: 4,
      decoration: BoxDecoration(color: tossDivider, borderRadius: BorderRadius.circular(2)),
    )),
  );
}

Future<T?> showTossBottomSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool isDismissible = true,
}) => _showTossSheet<T>(
  context: context, isDismissible: isDismissible, enableDrag: isDismissible,
  builder: (context) {
    final height = MediaQuery.sizeOf(context).height;
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: (height * .9 - keyboard).clamp(0.0, height)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        const TossSheetHandle(),
        Flexible(child: builder(context)),
      ]),
    );
  },
);

Future<T?> showTossScrollableSheet<T>({
  required BuildContext context,
  required ScrollableWidgetBuilder builder,
}) => _showTossSheet<T>(
  context: context, isDismissible: true, enableDrag: false,
  builder: (context) => DraggableScrollableSheet(
    expand: false, initialChildSize: .72, minChildSize: .45, maxChildSize: 1,
    builder: builder,
  ),
);

Future<T?> _showTossSheet<T>({
  required BuildContext context,
  required bool isDismissible,
  required bool enableDrag,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context, isScrollControlled: true, useSafeArea: true,
  isDismissible: isDismissible, enableDrag: enableDrag,
  backgroundColor: Colors.transparent,
  sheetAnimationStyle: MediaQuery.disableAnimationsOf(context) ? AnimationStyle.noAnimation : null,
  builder: (context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: Material(
      color: Colors.white,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      clipBehavior: Clip.antiAlias,
      child: SafeArea(top: false, child: builder(context)),
    ),
  ),
);

class TossRollingNumber extends StatelessWidget {
  const TossRollingNumber(this.value, {super.key, this.style, this.prefix = '', this.suffix = '원'});
  final num value;
  final TextStyle? style;
  final String prefix, suffix;
  String format(num number) => '$prefix${NumberFormat('#,###', 'ko_KR').format(number.round())}$suffix';
  @override
  Widget build(BuildContext context) => Semantics(
    label: format(value),
    child: ExcludeSemantics(child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 600),
      curve: Curves.easeOutExpo,
      builder: (_, amount, __) => Text(format(amount),
        style: (style ?? const TextStyle()).copyWith(fontFeatures: const [FontFeature.tabularFigures()])),
    )),
  );
}

class TossStaggeredItem extends StatefulWidget {
  const TossStaggeredItem({super.key, required this.index, required this.child});
  final int index;
  final Widget child;
  @override
  State<TossStaggeredItem> createState() => _TossStaggeredItemState();
}
class _TossStaggeredItemState extends State<TossStaggeredItem> with SingleTickerProviderStateMixin {
  late final controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
  late final curved = CurvedAnimation(parent: controller, curve: Curves.easeOutCubic);
  Timer? timer;
  bool scheduled = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      timer?.cancel();
      controller.value = 1;
      scheduled = true;
    } else if (!scheduled) {
      scheduled = true;
      timer = Timer(Duration(milliseconds: widget.index * 50), () { if (mounted) controller.forward(); });
    }
  }
  @override
  void dispose() { timer?.cancel(); curved.dispose(); controller.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: curved, child: AnimatedBuilder(animation: curved, child: widget.child,
      builder: (_, child) => Transform.translate(offset: Offset(0, 16 * (1 - curved.value)), child: child)),
  );
}

List<Widget> tossStaggered(List<Widget> children) => [
  for (var i = 0; i < children.length; i++)
    TossStaggeredItem(key: children[i].key, index: i, child: children[i]),
];

class TossButton extends StatelessWidget {
  const TossButton({super.key, required this.onPressed, required this.child})
      : icon = null, outlined = false, quiet = false;
  const TossButton.text({super.key, required this.onPressed, required this.child})
      : icon = null, outlined = false, quiet = true;
  const TossButton.outlined({super.key, required this.onPressed, required this.child})
      : icon = null, outlined = true, quiet = false;
  const TossButton.icon({super.key, required this.onPressed, required Widget label, required this.icon})
      : child = label, outlined = false, quiet = false;
  const TossButton.tonalIcon({super.key, required this.onPressed, required Widget label, required this.icon})
      : child = label, outlined = true, quiet = false;
  const TossButton.textIcon({super.key, required this.onPressed, required Widget label, required this.icon})
      : child = label, outlined = false, quiet = true;
  const TossButton.outlinedIcon({super.key, required this.onPressed, required Widget label, required this.icon})
      : child = label, outlined = true, quiet = false;
  final VoidCallback? onPressed;
  final Widget child;
  final Widget? icon;
  final bool outlined, quiet;
  @override
  Widget build(BuildContext context) {
    final foreground = outlined || quiet ? tossBlue : Colors.white;
    return TossBounceButton(onTap: onPressed, child: Opacity(
      opacity: onPressed == null ? .45 : 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: EdgeInsets.symmetric(horizontal: quiet ? 12 : 20, vertical: 12),
        decoration: BoxDecoration(
          color: quiet ? Colors.transparent : outlined ? tossBlue.withValues(alpha: .08) : tossBlue,
          borderRadius: BorderRadius.circular(16),
        ),
        child: IconTheme(data: IconThemeData(color: foreground, size: 22),
          child: DefaultTextStyle.merge(style: TextStyle(color: foreground, fontWeight: FontWeight.w600),
            child: icon == null ? Center(widthFactor: 1, child: child) : Row(mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [icon!, const SizedBox(width: 8), Flexible(child: child)]))),
      ),
    ));
  }
}

class TossIconButton extends StatelessWidget {
  const TossIconButton({super.key, required this.onPressed, required this.icon, this.tooltip});
  final VoidCallback? onPressed;
  final Widget icon;
  final String? tooltip;
  @override
  Widget build(BuildContext context) {
    final button = TossBounceButton(onTap: onPressed, semanticLabel: tooltip,
      child: SizedBox.square(dimension: 48, child: Center(child: icon)));
    return tooltip == null ? button : Tooltip(message: tooltip!, child: button);
  }
}

class TossListTile extends StatelessWidget {
  const TossListTile({super.key, this.title, this.subtitle, this.leading, this.trailing, this.contentPadding, this.onTap});
  final Widget? title, subtitle, leading, trailing;
  final EdgeInsetsGeometry? contentPadding;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => TossBounceButton(
    onTap: onTap,
    child: ListTile(title: title, subtitle: subtitle, leading: leading, trailing: trailing, contentPadding: contentPadding),
  );
}

class TossChoiceChip extends StatelessWidget {
  const TossChoiceChip({super.key, required this.label, required this.selected, required this.onSelected});
  final Widget label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  @override
  Widget build(BuildContext context) => Semantics(selected: selected, child: TossBounceButton(
    onTap: () => onSelected(!selected),
    child: Container(margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(color: selected ? tossBlue.withValues(alpha: .1) : tossBackground, borderRadius: BorderRadius.circular(14)),
      child: DefaultTextStyle.merge(style: TextStyle(color: selected ? tossBlue : tossText, fontWeight: FontWeight.w600), child: label)),
  ));
}

class TossSheetContent extends StatelessWidget {
  const TossSheetContent({super.key, required this.title, required this.content, required this.actions});
  final Widget title, content;
  final List<Widget> actions;
  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      DefaultTextStyle.merge(style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold), child: title),
      const SizedBox(height: 16), content, const SizedBox(height: 24),
      ...actions.map((action) => Padding(padding: const EdgeInsets.only(top: 8), child: action)),
    ]),
  );
}

Future<DateTime?> showTossDatePicker({required BuildContext context, required DateTime initialDate,
  required DateTime firstDate, required DateTime lastDate, String? helpText}) {
  var selected = initialDate;
  return showTossBottomSheet<DateTime>(context: context, builder: (context) => SingleChildScrollView(
    padding: const EdgeInsets.all(20),
    child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(helpText ?? '날짜를 선택해 주세요', style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      CalendarDatePicker(initialDate: initialDate, firstDate: firstDate, lastDate: lastDate, onDateChanged: (value) => selected = value),
      TossButton(onPressed: () => Navigator.pop(context, selected), child: const Text('이 날짜로 할게요')),
    ]),
  ));
}

class TossPageRoute<T> extends CupertinoPageRoute<T> {
  TossPageRoute({required super.builder});
  @override
  Duration get transitionDuration => navigator != null && MediaQuery.disableAnimationsOf(navigator!.context)
      ? Duration.zero : const Duration(milliseconds: 350);
}

class TossSwitchTile extends StatelessWidget {
  const TossSwitchTile({super.key, required this.value, required this.onChanged, this.title, this.subtitle, this.contentPadding});
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget? title, subtitle;
  final EdgeInsetsGeometry? contentPadding;
  @override
  Widget build(BuildContext context) => Semantics(toggled: value, child: TossListTile(
    contentPadding: contentPadding, title: title, subtitle: subtitle,
    onTap: () => onChanged(!value),
    trailing: IgnorePointer(child: Switch(value: value, onChanged: (_) {})),
  ));
}

class TossExpansionTile extends StatefulWidget {
  const TossExpansionTile({super.key, required this.title, this.subtitle, required this.children});
  final Widget title;
  final Widget? subtitle;
  final List<Widget> children;
  @override
  State<TossExpansionTile> createState() => _TossExpansionTileState();
}
class _TossExpansionTileState extends State<TossExpansionTile> {
  bool expanded = false;
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    expanded = PageStorage.maybeOf(context)?.readState(context) as bool? ?? expanded;
  }
  @override
  Widget build(BuildContext context) => Column(children: [
    Semantics(expanded: expanded, child: TossListTile(
      title: widget.title, subtitle: widget.subtitle,
      trailing: Icon(expanded ? Icons.expand_less : Icons.expand_more),
      onTap: () => setState(() {
        expanded = !expanded;
        PageStorage.maybeOf(context)?.writeState(context, expanded);
      }),
    )),
    AnimatedSize(duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 200),
      curve: Curves.easeOutCubic,
      child: expanded ? Column(children: widget.children) : const SizedBox.shrink()),
  ]);
}

class TossNavigationBar extends StatelessWidget {
  const TossNavigationBar({super.key, required this.selectedIndex, required this.onDestinationSelected, required this.destinations});
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;
  @override
  Widget build(BuildContext context) => Material(color: Colors.white, child: SafeArea(top: false,
    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final entry in destinations.indexed)
        Expanded(child: Semantics(selected: entry.$1 == selectedIndex,
          child: TossBounceButton(onTap: () => onDestinationSelected(entry.$1),
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 2),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                IconTheme(data: IconThemeData(color: entry.$1 == selectedIndex ? tossBlue : tossCaption), child: entry.$2.icon),
                const SizedBox(height: 8),
                Text(entry.$2.label, textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600,
                    color: entry.$1 == selectedIndex ? tossBlue : tossCaption)),
              ])),
          )),
        ),
    ]),
  ));
}
