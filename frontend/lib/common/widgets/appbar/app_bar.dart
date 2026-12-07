import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';
import '../../helper/helper_functions.dart';

class BasicAppbar extends StatelessWidget implements PreferredSizeWidget {
  const BasicAppbar({
    super.key,
    this.title,
    this.child,
    this.action,
    this.backgroundColor,
    this.hideBack = false,
    this.height,
    this.custom,
  });

  final Widget? title;
  final Widget? child;
  final Widget? action;
  final Color? backgroundColor;
  final bool hideBack;
  final double? height;
  final Widget? custom;

  void _handleBack(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      return;
    }

    if (custom != null) {
      navigator.pushReplacement(
        MaterialPageRoute<void>(builder: (_) => custom!),
      );
      return;
    }

    navigator.pushReplacementNamed('/home');
  }

  @override
  Widget build(BuildContext context) {
    final dark = HelperFunctions.isDarkMode(context);

    return AppBar(
      backgroundColor: backgroundColor ?? Colors.transparent,
      elevation: 0,
      centerTitle: true,
      automaticallyImplyLeading: false,
      toolbarHeight: height ?? 80,
      title: title ?? child ?? const SizedBox.shrink(),
      titleSpacing: 0,
      titleTextStyle: TextStyle(
        color: dark ? TColors.light : TColors.dark,
        fontSize: 20,
      ),
      actions: action == null ? null : <Widget>[action!],
      leading: hideBack
          ? null
          : IconButton(
              tooltip: 'Back',
              onPressed: () => _handleBack(context),
              icon: Container(
                height: 42,
                width: 42,
                decoration: BoxDecoration(
                  color: dark ? TColors.dark : TColors.accent,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  size: 15,
                  color: dark ? TColors.accent : TColors.dark,
                ),
              ),
            ),
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(height ?? 80);
}
