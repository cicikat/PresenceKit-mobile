import 'package:flutter/material.dart';

import '../../models/app_models.dart';

class SettingsModule extends StatelessWidget {
  const SettingsModule({
    super.key,
    required this.c,
    required this.title,
    required this.icon,
    required this.children,
  });

  final YxPalette c;
  final String title;
  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
    child: Material(
      color: c.surfaceSoft,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        shape: const Border(),
        collapsedShape: const Border(),
        leading: Icon(icon, color: c.character),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 16,
            color: c.ink1,
            fontWeight: FontWeight.w600,
          ),
        ),
        childrenPadding: const EdgeInsets.only(bottom: 12),
        children: children,
      ),
    ),
  );
}
