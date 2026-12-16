import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../constants/app_constants.dart';
import '../theme/app_colors.dart';

/// A player's character inside a circle of its colour.
class PlayerAvatar extends StatelessWidget {
  const PlayerAvatar({super.key, required this.index, this.size = 56});

  final int index;
  final double size;

  @override
  Widget build(BuildContext context) {
    final position = index % AppAssets.characters.length;

    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.08),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.avatarTints[position],
        border: Border.all(color: AppColors.surface, width: 3),
      ),
      child: SvgPicture.asset(
        AppAssets.characters[position],
        semanticsLabel: AppAssets.characterNames[position],
      ),
    );
  }
}
