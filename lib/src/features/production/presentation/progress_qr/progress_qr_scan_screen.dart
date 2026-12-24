import 'dart:async';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../core/widgets/scanner/scanner_shade.dart';
import 'qr_report_summary_card.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../app/app_routes.dart';
import '../../../../core/session/session.dart';
import '../../../../core/formatters/date_time_formatters.dart';
import '../../../../core/formatters/quantity_formatters.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/scanner/barcode_value.dart';
import '../../../../core/scanner/reliable_scanner_session.dart';
import '../../../../core/widgets/scanner/reliable_mobile_scanner.dart';
import '../../../../core/scanner/scanner_support.dart';
import '../../../../core/widgets/scanner/scan_status_pill.dart';
import '../../../../core/widgets/scanner/scanner_torch_button.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/scanned_preparation_roll_notes.dart';
import '../../../paddons/presentation/detail/paddon_detail_screen.dart';
import '../../data/progress_qr_lookup.dart';
import '../../logic/canonical_apparatus_display.dart';
import '../../logic/progress_qr/lookup_error_message.dart';
import '../../logic/progress_qr/lookup_policy.dart';
import '../../logic/progress_qr/report_text.dart' as report_text;
import '../../logic/progress_qr/progress_qr_passport.dart'
    show ProgressQrChangeView, progressQrCorrectionChanges;
import '../../models/production_map_models.dart';
import 'progress_qr_history_view.dart';
import '../../reports/progress_qr/progress_qr_pdf.dart';
import '../../models/worker_wip_qr_scan_args.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../../core/localization/urdu_aware_text.dart';

part 'scan_actions.dart';
part 'scan_views.dart';
part 'report_share_button.dart';
part 'report_sections.dart';
part 'timeline_widgets.dart';
part 'scanner_feedback.dart';

class _ProgressQrScanScreenState extends State<ProgressQrScanScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  final bool _scannerSupported = supportsLiveScanner;
  final _manualQrController = TextEditingController();
  ReliableScannerSession? _scannerSession;
  bool _processing = false;
  _QrScanStatus _scanStatus = _QrScanStatus.prompt;
  Object? _scanError;
  AdminProgressQrReport? _report;
  AdminPaddonSnapshot? _paddonReport;
  AdminRawMaterialLookup? _rawMaterialReport;
  AdminOpeningWipRecord? _openingWipReport;
  List<AdminApparatus> _apparatusCatalog = const [];
  bool _sharing = false;

  Map<String, String> get _apparatusNamesById =>
      canonicalApparatusNamesById(_apparatusCatalog);

  @override
  void initState() {
    super.initState();
    // Scan-only routes return the raw QR and never render apparatus names.
    if (!widget.scanOnly) {
      unawaited(_loadApparatusCatalog());
    }
    if (_scannerSupported) {
      _scannerSession = ReliableScannerSession(
        facing: CameraFacing.back,
        detectionSpeed: DetectionSpeed.noDuplicates,
        formats: const [BarcodeFormat.qrCode, BarcodeFormat.dataMatrix],
      );
    }
  }

  @override
  void dispose() {
    _manualQrController.dispose();
    final session = _scannerSession;
    if (session != null) {
      unawaited(session.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final report = _report;
    final paddonReport = _paddonReport;
    if (paddonReport != null) {
      return PaddonDetailScreen(
        code: paddonReport.paddon.code,
        snapshot: paddonReport,
        loader: () => MobileApi.instance.adminPaddonQrReport(
          paddonReport.paddon.code,
        ),
        apparatus: _apparatusCatalog,
        manageItems: false,
        bottom: AppSession.instance.workspaceProfile?.isAdminOrBrigader == true
            ? const ManagementDock(activeTab: ManagementDockTab.home)
            : null,
        footerBuilder: (context, _) => FilledButton.icon(
          key: const ValueKey('admin-paddon-scan-again'),
          onPressed: _scanAgain,
          icon: const Icon(Icons.qr_code_scanner_rounded),
          label: Text(
            context.l10n.productionText('worker.scanner.scan_again'),
          ),
        ),
      );
    }
    final rawMaterialReport = _rawMaterialReport;
    final openingWipReport = _openingWipReport;
    final scannerMode = report == null &&
        rawMaterialReport == null &&
        openingWipReport == null &&
        _scannerSupported;
    final backgroundColor =
        scannerMode ? Colors.black : scheme.surfaceContainerLow;
    final appBarTheme = theme.appBarTheme.copyWith(
      backgroundColor: backgroundColor,
      foregroundColor: scannerMode ? Colors.white : scheme.onSurface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
    );
    return Theme(
      data: theme.copyWith(appBarTheme: appBarTheme),
      child: AppShell(
        title: context.l10n.productionText('worker.action.scan'),
        subtitle: '',
        nativeTopBar: true,
        backgroundColor: backgroundColor,
        contentPadding: EdgeInsets.zero,
        child: report != null
            ? _QrReportView(
                report: report,
                apparatusNamesById: _apparatusNamesById,
                onScanAgain: _scanAgain,
                onShare: _shareCurrentReport,
                sharing: _sharing,
              )
            : rawMaterialReport != null
                ? _RawMaterialReportView(
                    report: rawMaterialReport,
                    apparatusNamesById: _apparatusNamesById,
                    onScanAgain: _scanAgain,
                    onShare: _shareCurrentReport,
                    sharing: _sharing,
                  )
                : openingWipReport != null
                    ? _OpeningWipQrReportView(
                        report: openingWipReport,
                        apparatusNamesById: _apparatusNamesById,
                        onScanAgain: _scanAgain,
                      )
                    : scannerMode
                        ? _ScannerView(
                            session: _scannerSession,
                            statusText: _statusText(context.l10n),
                            processing: _processing,
                            errorText: _scanStatus == _QrScanStatus.error ||
                                    _scanStatus == _QrScanStatus.cameraFailed
                                ? _statusText(context.l10n)
                                : null,
                            onDetect: _handleDetect,
                            onRetry: _startScanner,
                            onManualEntry: _showManualQrDialog,
                          )
                        : _UnsupportedScannerView(
                            onBack: Navigator.of(context).pop,
                            onManualEntry: _showManualQrDialog,
                            errorText: _scanStatus == _QrScanStatus.error ||
                                    _scanStatus == _QrScanStatus.invalidQr
                                ? _statusText(context.l10n)
                                : null,
                          ),
      ),
    );
  }
}
