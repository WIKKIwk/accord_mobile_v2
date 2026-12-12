import '../logic/paddon_detail_seed.dart';

class PaddonDetailArgs {
  const PaddonDetailArgs(
      {required this.code,
      this.initialSnapshot,
      this.apparatusId = '',
      this.apparatusName = ''});

  final String code;
  final String apparatusId;
  final String apparatusName;
  final PaddonDetailSeed? initialSnapshot;
}
