import 'package:flutter/material.dart';

import '../api/models.dart';
import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

/// Rounded surface card with a hairline border ("glass" in dark mode).
class SakuCard extends StatelessWidget {
  const SakuCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.radius = 24,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// Blue hero card (gradient + two decorative rings). Text on it: white,
/// [AppColors.mintText] (soft), [AppColors.mintBright] / [AppColors.peachBright].
class HeroCard extends StatelessWidget {
  const HeroCard({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.radius = 28});

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    Widget ring(double size, double alpha) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white.withValues(alpha: alpha), width: 1.5)),
        );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.primary, AppColors.deep],
          ),
        ),
        child: Stack(children: [
          Positioned(right: -60, top: -60, child: IgnorePointer(child: ring(200, 0.18))),
          Positioned(right: -20, top: -20, child: IgnorePointer(child: ring(120, 0.24))),
          Padding(padding: padding, child: child),
        ]),
      ),
    );
  }
}

/// Soft blurred blue blob placed behind hero areas (inside a [Stack]).
class GlowBlob extends StatelessWidget {
  const GlowBlob({super.key, this.size = 320, this.opacity = 1});

  final double size;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [
            AppColors.glow.withValues(alpha: AppColors.glow.a * opacity),
            AppColors.glow.withValues(alpha: 0),
          ]),
        ),
      ),
    );
  }
}

/// Puts a 1px divider between [children].
class DividedColumn extends StatelessWidget {
  const DividedColumn({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0) Divider(height: 1, thickness: 1, color: AppColors.divider),
          children[i],
        ],
      ],
    );
  }
}

/// "Title ........ Link" row above a section.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: AppTheme.num(fontSize: 17, fontWeight: FontWeight.w600))),
          if (action != null) TextLink(action!, onTap: onAction),
        ],
      ),
    );
  }
}

class TextLink extends StatelessWidget {
  const TextLink(this.label, {super.key, this.onTap, this.fontSize = 13, this.color});

  final String label;
  final VoidCallback? onTap;
  final double fontSize;

  /// Defaults to [AppColors.accent].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
        child: Text(label, style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: color ?? AppColors.accent)),
      ),
    );
  }
}

/// Uppercase small grey label.
class OverlineLabel extends StatelessWidget {
  const OverlineLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted, letterSpacing: 0.6),
      ),
    );
  }
}

class Pill extends StatelessWidget {
  const Pill(this.label, {super.key, this.bg, this.fg, this.fontSize = 11});

  final String label;

  /// Defaults to [AppColors.hover] / [AppColors.inkSoft].
  final Color? bg;
  final Color? fg;
  final double fontSize;

  factory Pill.budget(StatusAnggaran s, String label) => switch (s) {
        StatusAnggaran.aman => Pill(label, bg: AppColors.inBg, fg: AppColors.masuk),
        StatusAnggaran.hampir => Pill(label, bg: AppColors.warnBg, fg: AppColors.warnText),
        StatusAnggaran.lewat => Pill(label, bg: AppColors.outBg, fg: AppColors.outText),
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg ?? (AppColors.isDark ? AppColors.track : AppColors.background),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600, color: fg ?? AppColors.inkSoft),
      ),
    );
  }
}

Color budgetColor(StatusAnggaran s) => switch (s) {
      StatusAnggaran.aman => AppColors.primary,
      StatusAnggaran.hampir => AppColors.warn,
      StatusAnggaran.lewat => AppColors.out,
    };

class ProgressBar extends StatelessWidget {
  const ProgressBar({super.key, required this.value, required this.color, this.height = 6});

  /// 0..1 (clamped).
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: LinearProgressIndicator(
          value: value.clamp(0, 1),
          color: color,
          backgroundColor: AppColors.track,
        ),
      ),
    );
  }
}

/// Round tile with an icon or initials (a circle unless [radius] is given).
class IconTile extends StatelessWidget {
  const IconTile({super.key, this.icon, this.text, required this.bg, required this.fg, this.size = 40, this.radius});

  final IconData? icon;
  final String? text;
  final Color bg;
  final Color fg;
  final double size;
  final double? radius;

  factory IconTile.forTx(TipeTransaksi type, String initials, {double size = 40}) => switch (type) {
        TipeTransaksi.keluar => IconTile(text: initials, bg: AppColors.outBg, fg: AppColors.out, size: size),
        TipeTransaksi.masuk => IconTile(text: initials, bg: AppColors.inBg, fg: AppColors.masuk, size: size),
        TipeTransaksi.transfer => IconTile(text: initials, bg: AppColors.transferBg, fg: AppColors.transfer, size: size),
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(radius ?? size / 2)),
      child: icon != null
          ? Icon(icon, size: 20, color: fg)
          : Text(text ?? '', style: TextStyle(fontSize: size < 38 ? 11 : 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

Color txColor(TipeTransaksi t) => switch (t) {
      TipeTransaksi.keluar => AppColors.out,
      TipeTransaksi.masuk => AppColors.masuk,
      TipeTransaksi.transfer => AppColors.transfer,
    };

/// Pill segmented control (Keluar / Masuk / Transfer); the selected segment
/// is filled blue.
class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({super.key, required this.values, required this.selected, required this.labelOf, this.onChanged});

  final List<T> values;
  final T selected;
  final String Function(T) labelOf;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.isDark ? AppColors.surface : AppColors.track,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final v in values)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: _Segment(
                  label: labelOf(v),
                  on: v == selected,
                  onTap: onChanged == null ? null : () => onChanged!(v),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.label, required this.on, this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: on,
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? AppColors.primary : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: 14, fontWeight: on ? FontWeight.w600 : FontWeight.w500, color: on ? AppColors.onPrimary : AppColors.muted),
          ),
        ),
      ),
    );
  }
}

/// Coloured info/warning box with leading icon.
class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.icon, required this.bg, required this.fg, required this.child, this.borderColor});

  final IconData icon;
  final Color bg;
  final Color fg;
  final Color? borderColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(18),
        border: borderColor == null ? null : Border.all(color: borderColor!),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 1), child: Icon(icon, size: 18, color: fg)),
          const SizedBox(width: 10),
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: 13, height: 1.45, color: fg),
              child: child,
            ),
          ),
        ],
      ),
    );
  }
}

class PrimaryButton extends StatelessWidget {
  const PrimaryButton(this.label, {super.key, this.onPressed, this.height = 56, this.color});

  final String label;
  final VoidCallback? onPressed;
  final double height;

  /// Defaults to [AppColors.primary].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed ?? () {},
        style: FilledButton.styleFrom(
          backgroundColor: color ?? AppColors.primary,
          foregroundColor: Colors.white,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        child: Text(label),
      ),
    );
  }
}

class OutlineBtn extends StatelessWidget {
  const OutlineBtn(this.label, {super.key, this.onPressed, this.height = 40, this.color, this.borderColor, this.radius = 999, this.fontSize = 13});

  final String label;
  final VoidCallback? onPressed;
  final double height;

  /// Default [AppColors.ink] text on an [AppColors.borderStrong] outline.
  final Color? color;
  final Color? borderColor;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: OutlinedButton(
        onPressed: onPressed ?? () {},
        style: OutlinedButton.styleFrom(
          foregroundColor: color ?? AppColors.ink,
          backgroundColor: AppColors.surface,
          side: BorderSide(color: borderColor ?? AppColors.borderStrong),
          padding: const EdgeInsets.symmetric(horizontal: 16),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius)),
          textStyle: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600),
        ),
        child: Text(label),
      ),
    );
  }
}

/// 44px round icon button with a hairline border (header back/close/actions).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({super.key, required this.icon, required this.tooltip, this.onPressed, this.filled = false});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  /// Blue filled variant for the screen's main action (e.g. "tambah").
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: filled ? AppColors.primary : AppColors.surface,
        shape: CircleBorder(side: filled ? BorderSide.none : BorderSide(color: AppColors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, size: 22, color: filled ? AppColors.onPrimary : AppColors.ink, semanticLabel: tooltip),
          ),
        ),
      ),
    );
  }
}

/// Centered-title header used by pushed (non-tab) screens.
class SubPageHeader extends StatelessWidget {
  const SubPageHeader({super.key, required this.title, this.leadingIcon = Icons.chevron_left_rounded, this.leadingLabel = 'Kembali', this.trailing});

  final String title;
  final IconData leadingIcon;
  final String leadingLabel;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          RoundIconButton(icon: leadingIcon, tooltip: leadingLabel, onPressed: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 8),
          Expanded(
            child: Text(title, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppTheme.num(fontSize: 18, fontWeight: FontWeight.w600)),
          ),
          const SizedBox(width: 8),
          SizedBox(width: 44, height: 44, child: trailing),
        ],
      ),
    );
  }
}

/// Big amount display: "Rp 25.000".
class AmountDisplay extends StatelessWidget {
  const AmountDisplay({super.key, required this.amount, required this.color});

  final String amount;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(children: [
        TextSpan(text: 'Rp ', style: AppTheme.num(fontSize: 22, fontWeight: FontWeight.w600, color: AppColors.muted)),
        TextSpan(text: amount, style: AppTheme.num(fontSize: 44, fontWeight: FontWeight.w700, color: color)),
      ]),
      textAlign: TextAlign.center,
    );
  }
}

/// Key/value row inside a form-like card (Tanggal, Kategori, ...).
class FieldRow extends StatelessWidget {
  const FieldRow({super.key, required this.label, required this.value, this.trailing, this.onTap, this.valueWeight = FontWeight.w600});

  final String label;
  final String value;
  final Widget? trailing;
  final VoidCallback? onTap;
  final FontWeight valueWeight;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              SizedBox(width: 96, child: Text(label, style: TextStyle(fontSize: 13, color: AppColors.muted))),
              const SizedBox(width: 12),
              Expanded(child: Text(value, style: TextStyle(fontSize: 14, fontWeight: valueWeight))),
              if (trailing != null) ...[const SizedBox(width: 8), Flexible(child: trailing!)],
            ],
          ),
        ),
      ),
    );
  }
}

/// Grabber + rounded top container for modal bottom sheets.
Future<T?> showSakuSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surfaceRaised,
    barrierColor: AppColors.scrim,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 28 + MediaQuery.viewInsetsOf(ctx).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(width: 40, height: 4, decoration: BoxDecoration(color: AppColors.borderStrong, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 14),
          builder(ctx),
        ],
      ),
    ),
  );
}

/// Primary button that shows a spinner while [busy].
class BusyButton extends StatelessWidget {
  const BusyButton({super.key, required this.label, required this.busy, required this.onPressed, this.height = 56, this.color});

  final String label;
  final bool busy;
  final VoidCallback? onPressed;
  final double height;

  /// Defaults to [AppColors.primary].
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: FilledButton(
        onPressed: busy ? null : onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: color ?? AppColors.primary,
          foregroundColor: Colors.white,
          disabledBackgroundColor: (color ?? AppColors.primary).withValues(alpha: 0.45),
          disabledForegroundColor: Colors.white70,
          shape: const StadiumBorder(),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
        child: busy ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white)) : Text(label),
      ),
    );
  }
}
