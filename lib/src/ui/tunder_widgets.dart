import 'package:flutter/gestures.dart' show EagerGestureRecognizer;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Warna diambil dari logo dan website TunderCraft.
const tcNight = Color(0xFF060B1C);
const tcPanel = Color(0xF2111A36);
const tcField = Color(0xFF0A1128);
const tcLine = Color(0xFF2B3A66);
const tcVolt = Color(0xFF3D9BFF);
const tcVoltDeep = Color(0xFF1B4E94);
const tcGold = Color(0xFFFFD93B);
const tcGoldSoft = Color(0xFFFFF0A8);
const tcText = Color(0xFFF1F5FF);
const tcMuted = Color(0xFFA9B7DB);
const tcOk = Color(0xFF5BE49B);
const tcError = Color(0xFFFF8A97);

const pixelHeading = TextStyle(
  fontFamily: 'PressStart2P',
  fontSize: 12,
  height: 1.65,
);

ThemeData tunderTheme() {
  const scheme = ColorScheme.dark(
    primary: tcGold,
    onPrimary: tcNight,
    secondary: tcVolt,
    onSecondary: Colors.white,
    secondaryContainer: tcVoltDeep,
    onSecondaryContainer: Colors.white,
    surface: Color(0xFF111A36),
    onSurface: tcText,
    onSurfaceVariant: tcMuted,
    outline: tcLine,
    error: tcError,
    onError: tcNight,
  );
  OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: BorderSide(color: color, width: width),
  );
  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: tcNight,
    visualDensity: VisualDensity.standard,
    appBarTheme: const AppBarTheme(
      systemOverlayStyle: SystemUiOverlayStyle.light,
      backgroundColor: tcNight,
      foregroundColor: tcText,
      elevation: 0,
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: tcField,
      labelStyle: const TextStyle(color: tcMuted),
      hintStyle: const TextStyle(color: tcMuted),
      suffixIconColor: tcMuted,
      prefixIconColor: tcMuted,
      errorMaxLines: 4,
      helperMaxLines: 3,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: border(tcLine, 1.5),
      enabledBorder: border(tcLine, 1.5),
      focusedBorder: border(tcVolt, 2),
      errorBorder: border(tcError, 1.5),
      focusedErrorBorder: border(tcError, 2),
    ),
    textSelectionTheme: const TextSelectionThemeData(
      cursorColor: tcGold,
      selectionColor: tcVoltDeep,
      selectionHandleColor: tcGold,
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? tcNight : tcMuted,
      ),
      trackColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.selected) ? tcGold : tcField,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: tcVolt,
        minimumSize: const Size(48, 48),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
    ),
    dividerTheme: const DividerThemeData(color: tcLine),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF1C2A55),
      contentTextStyle: TextStyle(color: tcText),
      behavior: SnackBarBehavior.floating,
    ),
  );
}

/// Langit malam dengan kilat samar, digambar langsung tanpa berkas gambar.
class StormBackground extends StatelessWidget {
  const StormBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF1A2A63), Color(0xFF0D1638), tcNight],
          stops: [0, 0.45, 1],
        ),
      ),
      child: CustomPaint(painter: const _BoltPainter(), child: child),
    ),
  );
}

class _BoltPainter extends CustomPainter {
  const _BoltPainter();

  static const _bolts = [
    [0.94, 0.30, 0.82, 0.41, 0.91, 0.42, 0.76, 0.56],
    [0.05, 0.58, 0.17, 0.68, 0.08, 0.69, 0.21, 0.83],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (final points in _bolts) {
      final path = Path()
        ..moveTo(points[0] * size.width, points[1] * size.height);
      for (var i = 2; i < points.length; i += 2) {
        path.lineTo(points[i] * size.width, points[i + 1] * size.height);
      }
      for (final (width, alpha) in [(14.0, 0.06), (5.0, 0.12), (1.5, 0.35)]) {
        canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeJoin = StrokeJoin.miter
            ..color = tcVolt.withValues(alpha: alpha),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BoltPainter oldDelegate) => false;
}

class TunderCard extends StatelessWidget {
  const TunderCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: tcPanel,
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: tcLine, width: 1.5),
    ),
    child: Material(
      type: MaterialType.transparency,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class TunderButton extends StatelessWidget {
  const TunderButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.primary = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool primary;

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      minimumSize: const Size(48, 52),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      backgroundColor: primary ? tcGold : tcField,
      foregroundColor: primary ? tcNight : tcText,
      disabledBackgroundColor: tcLine,
      disabledForegroundColor: tcMuted,
      side: primary ? null : const BorderSide(color: tcLine, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    onPressed: onPressed,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class HoldToTalk extends StatefulWidget {
  const HoldToTalk({
    super.key,
    required this.available,
    required this.enabled,
    required this.label,
    required this.talkingLabel,
    required this.hint,
    required this.onTalkingChanged,
  });
  final ValueNotifier<bool> available;
  final bool enabled;
  final String label;
  final String talkingLabel;
  final String hint;
  final ValueChanged<bool> onTalkingChanged;

  @override
  State<HoldToTalk> createState() => _HoldToTalkState();
}

class _HoldToTalkState extends State<HoldToTalk> with WidgetsBindingObserver {
  bool _talking = false;
  int? _pointer;

  @override
  void initState() {
    super.initState();
    widget.available.addListener(_availabilityChanged);
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didUpdateWidget(HoldToTalk oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) _talking = false;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) _setTalking(false);
  }

  void _availabilityChanged() {
    if (!widget.available.value) _setTalking(false);
    if (mounted) setState(() {});
  }

  void _setTalking(bool talking) {
    talking = talking && widget.enabled && widget.available.value;
    if (_talking == talking) return;
    setState(() => _talking = talking);
    widget.onTalkingChanged(talking);
  }

  bool _inside(PointerEvent event) {
    final box = context.findRenderObject() as RenderBox;
    return box.size.contains(box.globalToLocal(event.position));
  }

  void _release(PointerEvent event) {
    if (event.pointer != _pointer) return;
    _pointer = null;
    _setTalking(false);
  }

  @override
  void dispose() {
    widget.available.removeListener(_availabilityChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.enabled && widget.available.value;
    return Semantics(
      button: true,
      enabled: enabled,
      toggled: _talking,
      label: _talking ? widget.talkingLabel : widget.label,
      hint: widget.hint,
      onTap: enabled ? () => _setTalking(!_talking) : null,
      child: FocusableActionDetector(
        enabled: enabled,
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _setTalking(!_talking);
              return null;
            },
          ),
        },
        child: Listener(
          onPointerDown: enabled
              ? (event) {
                  _pointer = event.pointer;
                  _setTalking(true);
                }
              : null,
          onPointerMove: (event) {
            if (event.pointer == _pointer) _setTalking(_inside(event));
          },
          onPointerUp: _release,
          onPointerCancel: _release,
          // The eager recognizer claims the touch so a surrounding scroll view never scrolls while a finger is on the button.
          child: RawGestureDetector(
            gestures: enabled
                ? {
                    EagerGestureRecognizer:
                        GestureRecognizerFactoryWithHandlers<
                          EagerGestureRecognizer
                        >(EagerGestureRecognizer.new, (_) {}),
                  }
                : const {},
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 64),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: !enabled
                    ? tcLine
                    : _talking
                    ? tcGold
                    : tcVoltDeep,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: _talking && enabled ? tcGoldSoft : tcVolt,
                  width: 2,
                ),
              ),
              child: ExcludeSemantics(
                child: Text(
                  _talking ? widget.talkingLabel : widget.label,
                  textAlign: TextAlign.center,
                  style: pixelHeading.copyWith(
                    color: _talking && enabled ? tcNight : Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
