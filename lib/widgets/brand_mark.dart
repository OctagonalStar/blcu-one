import 'package:material_ui/material_ui.dart';

import '../models/app_icon_style.dart';

class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    this.size = 44,
    this.showShadow = true,
    this.style = AppIconStyle.primary,
  });

  final double size;
  final bool showShadow;
  final AppIconStyle style;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(size * 0.28);
    final shadow = showShadow
        ? [
            BoxShadow(
              color: const Color(0xFF1558A6).withValues(alpha: 0.28),
              blurRadius: size * 0.35,
              offset: Offset(0, size * 0.14),
            ),
          ]
        : null;

    if (style == AppIconStyle.alternate) {
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(borderRadius: radius, boxShadow: shadow),
        clipBehavior: Clip.antiAlias,
        child: Image.asset(
          'assets/icon/blcu_one_app_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0E3F80), Color(0xFF1558A6), Color(0xFF2F80D9)],
        ),
        boxShadow: shadow,
      ),
      child: Center(
        child: Text(
          'B',
          style: TextStyle(
            color: Colors.white,
            fontSize: size * 0.48,
            fontWeight: FontWeight.w800,
            height: 1,
            letterSpacing: -0.5,
          ),
        ),
      ),
    );
  }
}
