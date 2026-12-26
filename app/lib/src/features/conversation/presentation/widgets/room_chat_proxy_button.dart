import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../data/services/buddy_service.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import 'workspace_links.dart';
import '../../../../design/theme/shapes.dart';

String? proxyPathIn(String body) {
  final m = RegExp(r'/v1/proxy/[0-9a-fA-F]{32}/').firstMatch(body);
  return m?.group(0);
}

String? proxyTitle(String body) {
  final m = RegExp(r'\*\*(.+?)\*\*').firstMatch(body);
  return m?.group(1)?.trim();
}

class ProxyOpenButton extends StatelessWidget {
  const ProxyOpenButton({
    required this.title,
    required this.service,
    required this.page,
  });

  final String title;
  final BuddyService service;
  final String page;

  Future<void> _open(BuildContext context) async {
    try {
      await openWorkspacePage(context, service, page, title: title);
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.couldNotOpenPreviewTryAgain,
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = workspacePageTarget(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Material(
        color: scheme.primary,
        shape: context.style.shapeOf(context.corners(12)),
        child: InkWell(
          customBorder: context.style.shapeOf(context.corners(12)),
          onTap: () => _open(context),
          child: Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  switch (target) {
                    WorkspacePageTarget.desk => AppIcons.layoutDashboard,
                    WorkspacePageTarget.screen => AppIcons.externalLink,
                    WorkspacePageTarget.browser => AppIcons.externalLink,
                  },
                  size: context.iconSize(16),
                  color: scheme.onPrimary,
                ),
                SizedBox(width: context.space(6)),
                Flexible(
                  child: Text(
                    switch (target) {
                      WorkspacePageTarget.desk => context.l10n.openOnTheDesk,
                      WorkspacePageTarget.screen => context.l10n.openPage,
                      WorkspacePageTarget.browser => context.l10n.openInBrowser,
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: scheme.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
