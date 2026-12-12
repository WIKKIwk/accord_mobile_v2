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
import '../../data/user_creation_repository.dart';
import '../../logic/role_assignments.dart';
import '../../logic/user_creation_roles.dart';
import '../widgets/apparatus_scope_picker.dart';
import '../../../../core/widgets/feedback/top_notice.dart';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

part 'user_role_form.dart';
part 'account_forms.dart';
part 'warehouse_and_material_forms.dart';
part 'user_form_fields.dart';

class UserCreateScreen extends StatefulWidget {
  const UserCreateScreen({super.key})
      : customerOnly = false,
        initialName = '';

  const UserCreateScreen.customer({super.key, this.initialName = ''})
      : customerOnly = true;

  final bool customerOnly;
  final String initialName;

  @override
  State<UserCreateScreen> createState() => _UserCreateScreenState();
}

const EdgeInsets _userCreatePagePadding = EdgeInsets.fromLTRB(
  12,
  8,
  12,
  24,
);
const double _userCreatePanelGap = 4;
const double _userCreateSectionRadius = 18;
const double _userCreateFieldGap = 12;
