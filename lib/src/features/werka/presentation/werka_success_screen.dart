import '../../../app/app_routes.dart';
import '../../../core/localization/app_localizations.dart';
import '../../shared/models/app_models.dart';
import 'widgets/dispatch_success_page.dart';
import 'package:flutter/widgets.dart';

class WerkaSuccessScreen extends StatelessWidget {
  const WerkaSuccessScreen({
    super.key,
    required this.record,
    this.returnRouteName,
    this.returnLabel,
  });

  final DispatchRecord record;
  final String? returnRouteName;
  final String? returnLabel;

  static WerkaSuccessScreen fromArgs(WerkaSuccessArgs args) {
    return WerkaSuccessScreen(
      record: args.record,
      returnRouteName: args.returnRouteName,
      returnLabel: args.returnLabel,
    );
  }

  String _title(AppLocalizations l10n) {
    if (record.eventType == 'customer_issue_pending') {
      return l10n.sentSuccess;
    }
    if (record.eventType == 'werka_unannounced_pending') {
      return l10n.createdSuccess;
    }
    return l10n.receivedSuccess;
  }

  String _subtitleLine(AppLocalizations l10n) {
    if (record.eventType == 'customer_issue_pending') {
      return l10n.sentToCustomerLine(record.sentQty, record.uom);
    }
    if (record.eventType == 'werka_unannounced_pending') {
      return l10n.createdLine(record.sentQty, record.uom);
    }
    return l10n.receivedLine(record.acceptedQty, record.uom);
  }

  bool get _returnsToCreateHub {
    return record.eventType == 'customer_issue_pending' ||
        record.eventType == 'werka_unannounced_pending';
  }

  String _ctaLabel(AppLocalizations l10n) {
    return returnLabel ??
        (_returnsToCreateHub ? l10n.createFlowBack : l10n.pendingListBack);
  }

  String get _targetRoute {
    return returnRouteName ??
        (_returnsToCreateHub ? AppRoutes.werkaCreateHub : AppRoutes.werkaHome);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return DispatchSuccessPage(
      title: _title(l10n),
      headline: record.id,
      message: _subtitleLine(l10n),
      returnLabel: _ctaLabel(l10n),
      returnRouteName: _targetRoute,
    );
  }
}

class WerkaSuccessArgs {
  const WerkaSuccessArgs({
    required this.record,
    this.returnRouteName,
    this.returnLabel,
  });

  final DispatchRecord record;
  final String? returnRouteName;
  final String? returnLabel;
}
