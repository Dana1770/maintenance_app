import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';

/// Standard AppBar used across all screens.
/// Set [showBack] to false for tab/root screens that shouldn't have a back arrow.
class AppNavBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final List<Widget>? actions;
  final Color backgroundColor;
  final VoidCallback? onBack;
  final bool showBack;

  const AppNavBar({
    super.key,
    required this.title,
    this.actions,
    this.backgroundColor = Colors.white,
    this.onBack,
    this.showBack = true,
  });

  @override
  Widget build(BuildContext context) {
    final canPop = showBack && Navigator.canPop(context);
    return AppBar(
      backgroundColor: backgroundColor,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: canPop
          ? IconButton(
              icon: const Icon(Icons.arrow_back_ios_new,
                  size: 18, color: AppTheme.textDark),
              onPressed: onBack ?? () => Navigator.pop(context),
            )
          : null,
      title: Text(title,
          style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AppTheme.textDark)),
      centerTitle: true,
      actions: actions,
    );
  }

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);
}
