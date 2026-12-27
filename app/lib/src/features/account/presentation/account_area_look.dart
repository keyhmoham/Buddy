import 'package:flutter/widgets.dart';

import '../../../design/tokens/app_icons.dart';
import '../domain/account_area.dart';

extension AccountAreaLook on AccountArea {
  IconData get icon => switch (this) {
    AccountArea.invitations => AppIcons.mail,
    AccountArea.wallet => AppIcons.wallet,
    AccountArea.usage => AppIcons.chartLine,
    AccountArea.account => AppIcons.shield,
  };
}
