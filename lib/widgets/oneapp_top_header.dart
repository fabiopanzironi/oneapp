import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class OneAppTopHeader extends StatelessWidget implements PreferredSizeWidget {
  final String? subtitle;
  final List<Widget>? actions;
  final Widget? leading;

  const OneAppTopHeader({
    super.key,
    this.subtitle,
    this.actions,
    this.leading,
  });

  @override
  Size get preferredSize => const Size.fromHeight(68);

  static Widget buildBrandMark({String? subtitle}) {
    Widget logoWidget;
    if (!kIsWeb && File('assets/logo.png').existsSync()) {
      logoWidget = ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: Image.file(
          File('assets/logo.png'),
          width: 40,
          height: 40,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => _fallbackOneStarBadge(),
        ),
      );
    } else {
      logoWidget = Image.asset(
        'assets/logo.png',
        width: 40,
        height: 40,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => _fallbackOneStarBadge(),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 4,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: logoWidget,
          ),
        ),
        const SizedBox(width: 10),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Text(
              'OneApp',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.5,
                color: Color(0xFF1F1F1F),
                height: 1.05,
              ),
            ),
            if (subtitle != null && subtitle.isNotEmpty)
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: Colors.black54,
                  height: 1.2,
                ),
              ),
          ],
        ),
      ],
    );
  }

  static Widget _fallbackOneStarBadge() {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: const Color(0xFF9E0B2B),
        borderRadius: BorderRadius.circular(11),
      ),
      child: Center(
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3.8),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.white,
      foregroundColor: const Color(0xFF1F1F1F),
      elevation: 0,
      scrolledUnderElevation: 1,
      toolbarHeight: 68,
      leading: leading,
      automaticallyImplyLeading: leading == null,
      titleSpacing: leading == null ? 16 : 4,
      title: buildBrandMark(subtitle: subtitle),
      actions: actions,
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, thickness: 1, color: Colors.grey.shade200),
      ),
    );
  }
}

class OneAppTopBanner extends StatelessWidget {
  final String? subtitle;
  final List<Widget>? actions;

  const OneAppTopBanner({
    super.key,
    this.subtitle,
    this.actions,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SafeArea(
            bottom: false,
            child: Container(
              height: 64,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  OneAppTopHeader.buildBrandMark(subtitle: subtitle),
                  const Spacer(),
                  if (actions != null) ...actions!,
                ],
              ),
            ),
          ),
          Divider(height: 1, thickness: 1, color: Colors.grey.shade200),
        ],
      ),
    );
  }
}
