import 'package:flutter/material.dart';
import 'package:frontend/core/constants/cscholar_constants.dart';

/// The single CSUCC brand mark (matches the identity block):
/// solid green rounded square with a white mortarboard.
/// All brand/identity instances use this — never ad-hoc icon boxes.
class CSUMark extends StatelessWidget {
  final double size;
  final double iconScale;

  const CSUMark({super.key, this.size = 36, this.iconScale = 0.62});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        // Brand block behind a white glyph: the fill token, so dark mode keeps
        // the mortarboard legible instead of putting white on the mint ink.
        color: CScholarColors.primaryFill,
        borderRadius: BorderRadius.circular(size * 0.24),
      ),
      child: Icon(Icons.school, size: size * iconScale, color: Colors.white),
    );
  }
}
