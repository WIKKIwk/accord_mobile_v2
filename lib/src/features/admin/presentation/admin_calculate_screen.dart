import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../app/app_routes.dart';
import '../../production/presentation/widgets/rezka_order_option_switches.dart';
import '../../../core/api/mobile_api.dart';
import '../../../core/formatters/quantity_formatters.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/session/session.dart';
import '../../../core/session/session_read_scope.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/buttons/app_action_button_styles.dart';
import '../../../core/widgets/feedback/m3_confirm_dialog.dart';
import '../../../core/widgets/feedback/spring_pressable.dart';
import '../../../core/widgets/forms/forms.dart';
import '../../../core/widgets/shell/app_shell.dart';
import '../../../core/widgets/display/order_image_provider.dart';
import '../../shared/models/app_models.dart';
import '../../../core/widgets/pickers/m3_picker_sheet.dart';
import '../../production/models/production_map_models.dart';
import '../../qolip/state/qolip_data_revision.dart';
import '../../production/state/calculate_order_store.dart';
import 'calculate_product_picker_loader.dart';
import 'admin_item_create_screen.dart';
import '../../production/logic/production_map_pechat_rules.dart';
import '../../production/logic/production_map_order_flow.dart';
import '../../production/models/production_map_editor_args.dart';
import '../../production/presentation/widgets/production_order_confirmation_sheet.dart';
import '../../management/presentation/widgets/management_dock.dart';
import '../../management/presentation/widgets/management_navigation_drawer.dart';
import '../../../core/navigation/drawer_navigation.dart';
import '../../../core/widgets/feedback/top_notice.dart';
import '../../production/logic/order_edit_error.dart';
import '../../production/presentation/widgets/opened_order_edit_error_dialog.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/localization/urdu_aware_text.dart';

part 'admin_calculate_screen__AdminCalculateScreenState_methods_01.dart';
part 'admin_calculate_screen__AdminCalculateScreenState_methods_02.dart';
part 'admin_calculate_screen__AdminCalculateScreenState_methods_03.dart';
part 'admin_calculate_screen__AdminCalculateScreenState_methods_04.dart';
part 'admin_calculate_screen_products.dart';
part 'admin_calculate_screen_combo.dart';
part 'admin_calculate_screen_models_part_01.dart';
part 'admin_calculate_screen_widgets_part_02.dart';
part 'admin_calculate_screen_declarations_part_03.dart';
part 'admin_calculate_screen_models_part_04.dart';
part 'admin_calculate_screen_declarations_part_05.dart';

const _calculateOrderTypeOptions = <String>['Rulon', 'Paket'];

class _AdminCalculateScreenState extends State<AdminCalculateScreen> {
  void _applyStateChange(void Function() update) => setState(update);

  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();
  final _customer = TextEditingController();
  final _product = TextEditingController();
  bool _multipleProducts = false;
  ProductionComboReference? _combo;
  String _comboLayoutSignature = '';
  String _comboScope = '';
  bool _loadingCombo = false;
  final List<_ProductControllers> _products = [];
  String _orderType = 'Rulon';
  CalculateOrderProductionOptions? _productionOptions =
      const CalculateOrderProductionOptions(
          printMethod: 'metal', coldGlue: false);
  final _kg = TextEditingController();
  final _frameProductSizeMm = TextEditingController();
  final _frameCount = TextEditingController();
  final _edgeAllowanceMm = TextEditingController();
  bool _calculateByVal = false;
  bool _duplicateRezkaLabels = false;
  bool _includeBobinaInNet = false;
  final _printValSizeMm = TextEditingController();
  final _wastePercent = TextEditingController(text: '5');
  final _rollCount = TextEditingController();
  final List<_LayerControllers> _layers = [_LayerControllers()];
  final _note = TextEditingController();
  final _color = TextEditingController();

  String _customerRef = '';
  String _itemCode = '';
  String _templateId = '';
  String _orderCode = '';
  String _sourceMapId = '';
  bool _templateIsFork = false;
  bool _recoveringOrderTemplate = false;
  String _templateVariantId = '';
  String _savedOrderRequestId = '';
  String _savedOrderRequestSignature = '';
  int _productCustomerGeneration = 0;
  bool _calculating = false;
  bool _openingSavedOrder = false;
  bool _openingAutomaticOrder = false;
  bool _savingOpenedOrder = false;
  bool _openingTrainingOrder = false;
  bool _uploadingImage = false;
  bool _editingAllFields = true;
  bool _applyingTemplate = false;
  bool _calculationListenersAttached = false;
  String _imageId = '';
  String _imageName = '';
  String _imageMime = '';
  String _imageUrl = '';
  String _imageLocalPath = '';
  int _imageSizeBytes = 0;
  CalculateResponse? _result;
  String _lastCalculatedSignature = '';
  String _error = '';

  void _updateComboState(VoidCallback action) => setState(action);


  OpenedOrderEditSource? get _openedOrderSource =>
      widget.openedOrder;

  OpenedOrderEditRestrictions get _orderEditRestrictions =>
      _openedOrderSource?.restrictions ?? const OpenedOrderEditRestrictions();
  bool get _orderEditDimensionsLocked => _orderEditRestrictions.dimensionsLocked;
  bool get _orderEditLayerStructureLocked =>
      _orderEditRestrictions.layerStructureLocked;
  bool _orderEditLayerLocked(int index) =>
      _orderEditRestrictions.lockedLayerIndices.contains(index);

  @override
  void initState() {
    super.initState();
    _editingAllFields = widget.template == null ||
        widget.pendingOrderId.isNotEmpty ||
        widget.openedOrder != null;
    _applyTemplate(widget.openedOrder?.template ?? widget.template);
    for (final controller in _calculationInputControllers) {
      controller.addListener(_handleCalculationInputChanged);
    }
    _calculationListenersAttached = true;
    unawaited(_warmQuickOrderTemplates());
  }

  @override
  void dispose() {
    for (final controller in _calculationInputControllers) {
      controller.removeListener(_handleCalculationInputChanged);
    }
    _calculationListenersAttached = false;
    _customer.dispose();
    _product.dispose();
    for (final row in _products) { row.dispose(); }
    _color.dispose();
    _kg.dispose();
    _frameProductSizeMm.dispose();
    _frameCount.dispose();
    _edgeAllowanceMm.dispose();
    _printValSizeMm.dispose();
    _wastePercent.dispose();
    _rollCount.dispose();
    for (final layer in _layers) {
      layer.dispose();
    }
    _note.dispose();
    super.dispose();
  }

  List<TextEditingController> get _calculationInputControllers => [
        _product,
        _kg,
        _frameProductSizeMm,
        _frameCount,
        _edgeAllowanceMm,
        _printValSizeMm,
        _wastePercent,
        _rollCount,
        for (final layer in _layers) ...[
          layer.material,
          layer.micron,
        ],
      ];

  List<CalculateLayerInput> get _layerInputs => _layers
      .map((layer) => layer.toInput())
      .toList(growable: false);

  CalculateResult? _plannedResult(CalculateResponse? response) {
    final inputs = _layerInputs;
    final plan = <int, CalculateLayerAlternative>{
      for (var index = 0; index < inputs.length; index++)
        if (inputs[index].effectivePlanned case final CalculateLayerAlternative opt)
          if (inputs[index].primaryOption == null ||
              !inputs[index].primaryOption!.matchesSpec(opt))
            index: opt,
    };
    return response?.results.where((result) {
      final overrides = result.resolvedLayerOverrides(inputs);
      if (overrides.length != plan.length) return false;
      for (final entry in plan.entries) {
        final actual = overrides[entry.key];
        if (actual == null || !actual.matchesSpec(entry.value)) return false;
      }
      return true;
    }).firstOrNull;
  }

  bool get _hasFreshCalculation =>
      !_calculating && !_loadingCombo &&
      _plannedResult(_result) != null && _lastCalculatedSignature == _calculationSignature() &&
      (!_needsComboIdentity || _hasCurrentCombo);

  Future<void> _saveOpenedOrder() async {
    final source = _openedOrderSource;
    if (source == null ||
        _savingOpenedOrder ||
        !_hasFreshCalculation ||
        !(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    setState(() {
      _savingOpenedOrder = true;
      _error = '';
    });
    try {
      await MobileApi.instance.adminSaveOpenedOrderEdit(
        source: source,
        template: _buildTemplateDraft(),
      );
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = openedOrderEditErrorReason(error);
        });
        await showOpenedOrderEditErrorDialog(
          context,
          error: error,
          orderNumber: source.template.orderNumber,
          saving: true,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingOpenedOrder = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bottomPadding = MediaQuery.viewPaddingOf(context).bottom + 136.0;
    final children = _editingAllFields || _multipleProducts
        ? _fullEditChildren(l10n)
        : _compactTemplateChildren(l10n);
    final resolvedName = _resolvedOrderName().trim();
    final defaultOrderLabel = l10n.adminText('calculate.order');
    final pageTitle = resolvedName.isEmpty || resolvedName == defaultOrderLabel
        ? l10n.adminText('calculate.order_open')
        : resolvedName;
    return AppShell(
      drawer: ManagementNavigationDrawer(
        selectedIndex: 0,
        selectedRouteName: AppRoutes.adminCalculate,
        onNavigate: _openDrawerRoute,
      ),
      title: widget.trainingMode
          ? l10n.adminText('calculate.training_title')
          : pageTitle,
      subtitle: widget.openedOrder != null
          ? '№${widget.openedOrder!.template.orderNumber} · Buyurtmani tahrirlash'
          : widget.trainingMode
              ? l10n.adminText('calculate.test_mode')
              : '',
      nativeTopBar: true,
      resizeToAvoidBottomInset: false,
      nativeTitleTextStyle: AppTheme.nativeAppBarTitleStyle(context),
      actions: [
        if (widget.openedOrder == null)
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: AppShellIconAction(
              icon: Icons.list_alt_rounded,
              size: 38,
              onTap: _openOrders,
            ),
          ),
        if (!_editingAllFields && widget.pendingOrderId.isEmpty)
          AppShellIconAction(icon: Icons.edit_outlined, onTap: _enableFullEdit),
      ],
      bottom: const ManagementDock(activeTab: ManagementDockTab.home),
      bottomDockFadeStrength: null,
      contentPadding: EdgeInsets.zero,
      child: ColoredBox(
        color: AppTheme.shellStart(context),
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                8,
                12,
                8,
                bottomPadding + MediaQuery.viewInsetsOf(context).bottom,
              ),
              children: children,
            ),
          ),
        ),
      ),
    );
  }
}
