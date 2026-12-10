import 'reference_typography.dart';
import 'common_widgets.dart';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import '../l10n/l10n.dart';
import '../models/app_models.dart';
import '../models/ui_layout.dart';
import 'conversation_presentation.dart';

bool hasReferenceShell(DailyLayout layout) =>
    layout == DailyLayout.letter ||
    layout == DailyLayout.reverie ||
    layout == DailyLayout.noir;

class ReferenceLayoutShell extends StatelessWidget {
  const ReferenceLayoutShell({
    super.key,
    required this.layout,
    required this.route,
    required this.c,
    required this.name,
    required this.onRoute,
    required this.onMenu,
    required this.onSettings,
    required this.onToggleTheme,
    required this.dark,
    required this.child,
    this.connected = false,
    this.avatarBytes,
    this.onDetails,
    this.userName = '',
    this.userAvatarBytes,
  });
  final DailyLayout layout;
  final AppRoute route;
  final YxPalette c;
  final String name;
  final ValueChanged<AppRoute> onRoute;
  final VoidCallback onMenu;
  final VoidCallback onSettings;
  final VoidCallback onToggleTheme;
  final bool dark;
  final Widget child;
  final bool connected;
  final Uint8List? avatarBytes;
  final VoidCallback? onDetails;
  final String userName;
  final Uint8List? userAvatarBytes;
  @override
  Widget build(BuildContext context) => ConversationPresentation(
    daily: layout,
    child: Column(
      children: [
        if (hasReferenceShell(layout) && route != AppRoute.dream)
          ReferenceHeader(
            c: c,
            layout: layout,
            route: route,
            name: name,
            onRoute: onRoute,
            onMenu: onMenu,
            onSettings: onSettings,
            onToggleTheme: onToggleTheme,
            dark: dark,
            connected: connected,
            avatarBytes: avatarBytes,
            onDetails: onDetails,
            userName: userName,
            userAvatarBytes: userAvatarBytes,
          ),
        Expanded(child: child),
      ],
    ),
  );
}

class ReferenceHeader extends StatelessWidget {
  const ReferenceHeader({
    super.key,
    required this.c,
    required this.layout,
    required this.route,
    required this.name,
    required this.onRoute,
    required this.onMenu,
    required this.onSettings,
    required this.onToggleTheme,
    required this.dark,
    this.connected = false,
    this.avatarBytes,
    this.onDetails,
    this.userName = '',
    this.userAvatarBytes,
  });
  final YxPalette c;
  final DailyLayout layout;
  final AppRoute route;
  final String name;
  final ValueChanged<AppRoute> onRoute;
  final VoidCallback onMenu;
  final VoidCallback onSettings;
  final VoidCallback onToggleTheme;
  final bool dark;
  final bool connected;
  final Uint8List? avatarBytes;
  final VoidCallback? onDetails;
  final String userName;
  final Uint8List? userAvatarBytes;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final trimmedUser = userName.trim();
    final emblemChar = trimmedUser.isEmpty
        ? 'P'
        : trimmedUser.characters.first.toUpperCase();
    return SafeArea(
      bottom: false,
      child: Container(
        height: 58,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(
            bottom: BorderSide(color: c.surfaceEdge, width: 0.5),
          ),
        ),
        child: Row(
          children: [
            // Personal emblem: opens the layered drawer.
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: onMenu,
                customBorder: const CircleBorder(),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: c.characterSoft,
                    // Work order H: round like the companion avatar beside
                    // it (same 34px slot), not a rounded square.
                    shape: BoxShape.circle,
                    border: Border.all(color: c.ink4),
                    image: userAvatarBytes == null
                        ? null
                        : DecorationImage(
                            image: MemoryImage(userAvatarBytes!),
                            fit: BoxFit.cover,
                          ),
                  ),
                  child: userAvatarBytes == null
                      ? Center(
                          child: Text(
                            emblemChar,
                            style: referenceSerif(
                              c,
                              15,
                              color: c.character,
                            ).copyWith(fontWeight: FontWeight.w600),
                          ),
                        )
                      : null,
                ),
              ),
            ),
            const SizedBox(width: 11),
            ChatConnectionAvatar(
              c: c,
              size: 34,
              imageBytes: avatarBytes,
              name: name,
              connected: connected,
              onDetails: onDetails ?? onSettings,
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: referenceSerif(
                      c,
                      16,
                      color: c.ink1,
                    ).copyWith(fontWeight: FontWeight.w600, height: 1.2),
                  ),

                ],
              ),
            ),
            // Reserved clock slot: placeholder only, never navigates.
            IconButton(
              onPressed: () {},
              tooltip: l.topBarReserved,
              icon: Icon(
                Icons.schedule_outlined,
                size: 18,
                color: c.ink2,
              ),
            ),
            // Single day/night entry point for the whole screen.
            IconButton(
              onPressed: onToggleTheme,
              tooltip: dark ? l.switchToLightTooltip : l.switchToDarkTooltip,
              icon: Icon(Icons.contrast, size: 18, color: c.ink2),
            ),
          ],
        ),
      ),
    );
  }
}
