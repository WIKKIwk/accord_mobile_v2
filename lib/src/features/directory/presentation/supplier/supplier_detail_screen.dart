import '../../../../app/app_routes.dart';
import '../../../../core/formatters/name_initials.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/timers/retry_after_countdown.dart';
import '../../../../core/widgets/forms/inline_phone_field.dart';
import '../../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../../core/widgets/lists/app_segment_surface_card.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/access_code_field.dart';
import '../../../shared/presentation/widgets/profile_controls_toggle.dart';
import '../../../shared/presentation/widgets/profile_info_chip.dart';
import '../../../chat/models/chat_models.dart';
import '../../../chat/presentation/widgets/chat_profile_action_button.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../shared/presentation/widgets/profile_header.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

part 'supplier_profile.dart';
part 'supplier_detail_card.dart';

const double _supplierDetailPanelGap = 4;
const double _supplierDetailButtonRadius = 14;
