import '../../../../core/api/mobile_api.dart';
import '../../../../core/session/session.dart';
import '../../../../core/localization/app_localizations.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/timers/retry_after_countdown.dart';
import '../../../../core/widgets/forms/forms.dart';
import '../../../../core/widgets/shell/app_loading_indicator.dart';
import '../../../../core/widgets/shell/app_retry_state.dart';
import '../../../../core/widgets/shell/app_shell.dart';
import '../../../shared/models/app_models.dart';
import '../../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../state/user_directory_cache.dart';
import '../../../management/presentation/widgets/management_dock.dart';
import '../../logic/role_assignments.dart';
import '../widgets/apparatus_scope_picker.dart';
import '../../../../core/widgets/feedback/top_notice.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

part 'user_role_form.dart';
part 'account_forms.dart';
part 'warehouse_and_material_forms.dart';
part 'user_form_fields.dart';

const AdminRoleDefinition _materialTaminotchiRoleDefinition =
    AdminRoleDefinition(
  id: 'material_taminotchi',
  label: 'Material taminotchisi',
  baseRole: UserRole.materialTaminotchi,
  capabilityCodes: [
    'gscale.catalog.read',
    'gscale.print',
    'rps.batch.manage',
    'catalog.item.create',
    'raw_material.assign',
  ],
  system: true,
);

const AdminRoleDefinition _boyoqchiRoleDefinition = AdminRoleDefinition(
  id: 'boyoqchi',
  label: 'Bo‘yoqchi',
  baseRole: UserRole.boyoqchi,
  capabilityCodes: [
    'boyoqchi.access',
    'returned_paint.request.read',
  ],
  system: true,
);

const EdgeInsets _userCreatePagePadding = EdgeInsets.fromLTRB(
  12,
  8,
  12,
  24,
);
const double _userCreatePanelGap = 4;
const double _userCreateSectionRadius = 18;
const double _userCreateFieldGap = 12;
