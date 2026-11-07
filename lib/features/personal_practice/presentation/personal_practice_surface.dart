import 'package:flutter/material.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_radius.dart';

class PersonalPracticeSurface extends StatelessWidget {
  const PersonalPracticeSurface({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    clipBehavior: Clip.antiAlias,
    shape: const RoundedRectangleBorder(
      borderRadius: AppRadius.large,
      side: BorderSide(color: AppColors.border),
    ),
    child: child,
  );
}
