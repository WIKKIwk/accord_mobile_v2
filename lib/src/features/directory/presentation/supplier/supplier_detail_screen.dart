import '../../../../app/app_routes.dart';
import '../../../../core/formatters/name_initials.dart';
import '../../../../core/api/mobile_api.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/timers/retry_after_countdown.dart';
import '../../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../../core/widgets/display/app_detail_field.dart';
import '../../../../core/widgets/display/app_status_chip.dart';
import '../../../../core/widgets/lists/app_segment_surface_card.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../shared/models/app_models.dart';
import '../../../shared/presentation/widgets/profile_info_chip.dart';
import '../../../chat/models/chat_models.dart';
import '../../../chat/presentation/widgets/chat_profile_action_button.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../../shared/presentation/widgets/profile_avatar.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../../../core/localization/urdu_aware_text.dart';

part 'supplier_profile.dart';
part 'supplier_detail_card.dart';
part 'supplier_contact.dart';

const double _supplierDetailPanelGap = 4;
const double _supplierDetailButtonRadius = 14;
