import 'package:flutter/material.dart';
import 'theme.dart';
import 'data.dart';

// ───────────── Navigation helpers (animated slide + fade) ─────────────
Route<T> slideRoute<T>(Widget page) => PageRouteBuilder<T>(
  transitionDuration: const Duration(milliseconds: 320),
  pageBuilder: (_, _, _) => page,
  transitionsBuilder: (_, a, _, child) {
    final curved = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween(
          begin: const Offset(.08, 0),
          end: Offset.zero,
        ).animate(curved),
        child: child,
      ),
    );
  },
);

void go(BuildContext c, Widget w) => Navigator.push(c, slideRoute(w));
void goHome(BuildContext c, Widget w) =>
    Navigator.pushAndRemoveUntil(c, slideRoute(w), (r) => false);

/// Animated pop-up (used by the Add Expense / Add Subscription modals).
Future<T?> showPopup<T>(BuildContext context, Widget child) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close',
      barrierColor: C.midnightPurple.withValues(alpha: .55),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, _, _) => child,
      transitionBuilder: (_, a, _, w) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
          scale: Tween(
            begin: .92,
            end: 1.0,
          ).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
          child: w,
        ),
      ),
    );

void snack(BuildContext c, String m) => ScaffoldMessenger.of(c).showSnackBar(
  SnackBar(
    content: Text(
      m,
      style: ts(13, w: FontWeight.w600, c: Colors.white),
    ),
    backgroundColor: C.deepPurple,
    behavior: SnackBarBehavior.floating,
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
  ),
);

// ───────────── Animations ─────────────

/// Shrinks slightly while pressed (tap feedback).
class Pressable extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  const Pressable({
    super.key,
    required this.child,
    this.onTap,
    this.scale = .96,
  });
  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool down = false;
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTapDown: (_) => setState(() => down = true),
    onTapUp: (_) => setState(() => down = false),
    onTapCancel: () => setState(() => down = false),
    onTap: widget.onTap,
    child: AnimatedScale(
      scale: down ? widget.scale : 1,
      duration: const Duration(milliseconds: 100),
      curve: Curves.easeOut,
      child: widget.child,
    ),
  );
}

/// Fades + slides its child in (use `delayMs` to stagger a list).
class FadeSlide extends StatefulWidget {
  final Widget child;
  final int delayMs;
  const FadeSlide({super.key, required this.child, this.delayMs = 0});
  @override
  State<FadeSlide> createState() => _FadeSlideState();
}

class _FadeSlideState extends State<FadeSlide> {
  bool show = false;
  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) setState(() => show = true);
    });
  }

  @override
  Widget build(BuildContext context) => AnimatedOpacity(
    opacity: show ? 1 : 0,
    duration: const Duration(milliseconds: 450),
    curve: Curves.easeOut,
    child: AnimatedSlide(
      offset: show ? Offset.zero : const Offset(0, .06),
      duration: const Duration(milliseconds: 450),
      curve: Curves.easeOutCubic,
      child: widget.child,
    ),
  );
}

/// Peso amount that counts up / down smoothly when the value changes.
class CountUp extends StatelessWidget {
  final double value;
  final TextStyle style;
  const CountUp(this.value, {super.key, required this.style});
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: value),
    duration: const Duration(milliseconds: 900),
    curve: Curves.easeOutCubic,
    builder: (_, v, _) => Text(peso(v), style: style),
  );
}

/// Progress bar that animates to its value.
class AnimatedBar extends StatelessWidget {
  final double value;
  const AnimatedBar(this.value, {super.key});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => LinearProgressIndicator(
        value: v,
        minHeight: 10,
        backgroundColor: Colors.white24,
        valueColor: const AlwaysStoppedAnimation(C.brightLavender),
      ),
    ),
  );
}

// ───────────── Building blocks ─────────────
class Box extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const Box({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: padding,
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: C.lightLavender),
      boxShadow: [
        BoxShadow(
          color: C.royalPurple.withValues(alpha: .06),
          blurRadius: 14,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: child,
  );
}

Widget deepCard(Widget child) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: C.deepPurple,
    borderRadius: BorderRadius.circular(16),
    boxShadow: [
      BoxShadow(
        color: C.deepPurple.withValues(alpha: .25),
        blurRadius: 18,
        offset: const Offset(0, 8),
      ),
    ],
  ),
  child: child,
);

Widget sectionLabel(String t) => Padding(
  padding: const EdgeInsets.only(top: 20, bottom: 8),
  child: Text(
    t.toUpperCase(),
    style: ts(12, w: FontWeight.w700, c: C.bodyText),
  ),
);

/// Primary (royal purple) or soft (lavender) button with press animation.
class PButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool soft;
  const PButton(
    this.label,
    this.icon,
    this.onTap, {
    super.key,
    this.soft = false,
  });
  @override
  Widget build(BuildContext context) {
    final fg = soft ? C.deepPurple : Colors.white;
    return Pressable(
      onTap: onTap,
      child: Container(
        width: double.infinity,
        height: 52,
        decoration: BoxDecoration(
          color: soft ? C.lightLavender : C.royalPurple,
          borderRadius: BorderRadius.circular(12),
          boxShadow: soft
              ? null
              : [
                  BoxShadow(
                    color: C.royalPurple.withValues(alpha: .3),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Row(
            key: ValueKey(label),
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: fg),
              const SizedBox(width: 8),
              Text(
                label,
                style: ts(15, w: FontWeight.w700, c: fg),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class RoundBack extends StatelessWidget {
  const RoundBack({super.key});
  @override
  Widget build(BuildContext context) => Pressable(
    onTap: () => Navigator.maybePop(context),
    child: Container(
      width: 40,
      height: 40,
      decoration: const BoxDecoration(
        color: C.lightLavender,
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.arrow_back, size: 20, color: C.deepPurple),
    ),
  );
}

OutlineInputBorder _b(Color c) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(12),
  borderSide: BorderSide(color: c, width: 1.5),
);

class Field extends StatelessWidget {
  final String label, hint;
  final IconData? icon;
  final TextEditingController c;
  final bool obscure;
  final TextInputType? type;
  final String? error, prefix;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  const Field(
    this.label,
    this.c, {
    super.key,
    this.hint = '',
    this.icon,
    this.obscure = false,
    this.type,
    this.error,
    this.prefix,
    this.suffix,
    this.onChanged,
  });
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (label.isNotEmpty) ...[
        Text(
          label,
          style: ts(12, w: FontWeight.w600, c: C.bodyText),
        ),
        const SizedBox(height: 6),
      ],
      TextField(
        controller: c,
        obscureText: obscure,
        keyboardType: type,
        onChanged: onChanged,
        style: ts(14),
        cursorColor: C.royalPurple,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: ts(14, c: C.mutedPurple),
          prefixIcon: icon == null
              ? null
              : Icon(icon, color: C.royalPurple, size: 20),
          prefixText: prefix,
          prefixStyle: ts(16, w: FontWeight.w700, c: C.royalPurple),
          suffixIcon: suffix,
          errorText: error,
          filled: true,
          fillColor: C.background,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 16,
          ),
          border: _b(C.lightLavender),
          enabledBorder: _b(C.lightLavender),
          focusedBorder: _b(C.royalPurple),
          errorBorder: _b(C.error),
          focusedErrorBorder: _b(C.error),
        ),
      ),
    ],
  );
}

class Tag extends StatelessWidget {
  final String text;
  final Color bg, fg;
  const Tag(
    this.text, {
    super.key,
    this.bg = C.lightLavender,
    this.fg = C.deepPurple,
  });
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: ts(11, w: FontWeight.w700, c: fg),
    ),
  );
}

class Dot extends StatelessWidget {
  final IconData icon;
  final Color bg, fg;
  final double size;
  const Dot(
    this.icon, {
    super.key,
    this.bg = C.surfaceLow,
    this.fg = C.deepPurple,
    this.size = 40,
  });
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: bg,
      shape: BoxShape.circle,
      border: Border.all(color: C.lightLavender),
    ),
    child: Icon(icon, color: fg, size: size / 2),
  );
}

/// Progress bar for white cards (light track, purple fill). See AnimatedBar for dark cards.
class SoftBar extends StatelessWidget {
  final double value;
  final Color color;
  const SoftBar(this.value, {super.key, this.color = C.royalPurple});
  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(8),
    child: TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.clamp(0.0, 1.0).toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (_, v, _) => LinearProgressIndicator(
        value: v,
        minHeight: 10,
        backgroundColor: C.lightLavender,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    ),
  );
}

/// Circle avatar with initials (e.g. "LC").
class Initials extends StatelessWidget {
  final String text;
  final double size;
  const Initials(this.text, {super.key, this.size = 40});
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: const BoxDecoration(
      color: C.lightLavender,
      shape: BoxShape.circle,
    ),
    child: Text(
      text,
      style: ts(size * .35, w: FontWeight.w700, c: C.deepPurple),
    ),
  );
}
