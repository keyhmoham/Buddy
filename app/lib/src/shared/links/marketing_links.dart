import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/page_app_bar.dart';
import '../navigation/app_paths.dart';
import '../navigation/app_routes.dart';

const pricingBlurb =
    'Tooti is free to start. Buy credits for agent work, models and compute. '
    'Granted and purchased credits appear in your wallet; projects spend from '
    'the balance of whoever pays for the work.';

const howItWorksBlurb =
    'Create a project, add agents and apps, and work in rooms and chats. '
    'Your personal Decillion assistant has a chat of its own. Invite people, share files, '
    'and let agents handle research and routine work with your approval.';

/// A short public page: what it costs, or how it works.
class MarketingPage extends StatelessWidget {
  const MarketingPage({super.key, required this.title, required this.body});
  final String title, body;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.surfaceColor(SurfaceRole.page),
    appBar: PageAppBar(
      title: Text(title),
      // The first page of someone who came by its address has nothing before it.
      leading: Navigator.of(context).canPop()
          ? null
          : BackButton(onPressed: () => AppRoutes.current.go(context, AppPaths.home)),
    ),
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 640),
        child: ListView(
          padding: context.insets(const EdgeInsets.fromLTRB(20, 8, 20, 28)),
          children: [Text(body, style: TextStyle(height: 1.45, fontSize: context.text.body))],
        ),
      ),
    ),
  );
}

/// Compact text links for the signed-out auth shell.
class MarketingLinkRow extends StatelessWidget {
  const MarketingLinkRow({super.key});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: context.space(16),
      children: [
        TextButton(
          onPressed: () => unawaited(AppRoutes.current.open(context, AppPaths.pricing)),
          child: Text(context.l10n.pricing),
        ),
        TextButton(
          onPressed: () => unawaited(AppRoutes.current.open(context, AppPaths.howItWorks)),
          child: Text(context.l10n.howItWorks),
        ),
      ],
    );
  }
}
