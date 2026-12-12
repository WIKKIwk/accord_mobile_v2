import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/api/mobile_api.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/scanner/barcode_value.dart';
import '../../../core/scanner/reliable_scanner_session.dart';
import '../../../core/widgets/scanner/reliable_mobile_scanner.dart';
import '../../../core/scanner/scanner_support.dart';
import '../../../core/widgets/scanner/scan_status_pill.dart';
import '../../../core/widgets/scanner/scanner_torch_button.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../shared/models/app_models.dart';

part 'qolip_cell_qr_scan_screen_widgets_part_01.dart';
part 'qolip_cell_qr_scan_screen_declarations_part_02.dart';
