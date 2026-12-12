import '../../../core/api/mobile_api.dart' show CalculateOrderTemplate;

class OrderCalculatorArgs {
  const OrderCalculatorArgs({
    this.pendingOrderId = '',
    this.template,
    this.trainingMode = false,
    this.trainingApparatus = '',
    this.trainingApparatusId = '',
  });

  final CalculateOrderTemplate? template;
  final String pendingOrderId;
  final bool trainingMode;
  final String trainingApparatus;
  final String trainingApparatusId;
}
