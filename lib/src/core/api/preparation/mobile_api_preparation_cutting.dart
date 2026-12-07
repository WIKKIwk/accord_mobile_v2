part of '../mobile_api.dart';

extension MobileApiPreparationCutting on MobileApi {
  Future<PreparationCuttingJob> preparationSubmitCutting(
      Map<String, Object?> plan) async {
    final response = await _preparationSettingsRequest(
      'cutting/submit',
      method: 'POST',
      settings: plan,
    );
    return _preparationCuttingJob(response);
  }

  Future<List<PreparationCuttingJob>> preparationCuttingQueue() async {
    final response =
        await _preparationSettingsRequest('cutting/queue', worker: true);
    return _preparationCuttingJobs(response);
  }

  Future<({String date, List<PreparationCuttingJob> jobs})>
      preparationCuttingDaily({String? date}) async {
    final query = date == null ? '' : '?date=${Uri.encodeQueryComponent(date)}';
    final response =
        await _preparationSettingsRequest('cutting/daily$query', worker: true);
    return (
      date: response['date'] as String,
      jobs: _preparationCuttingJobs(response)
    );
  }

  Future<PreparationCuttingJob> preparationCuttingAction(
      int jobId, Map<String, Object?> command) async {
    final response = await _preparationSettingsRequest(
      'cutting/queue/$jobId/action',
      method: 'POST',
      settings: command,
      worker: true,
    );
    return _preparationCuttingJob(response);
  }
}

PreparationCuttingJob _preparationCuttingJob(Map<String, dynamic> response) =>
    PreparationCuttingJob.fromJson(response['job'] as Map<String, dynamic>);

List<PreparationCuttingJob> _preparationCuttingJobs(
        Map<String, dynamic> response) =>
    (response['jobs'] as List)
        .map((job) =>
            PreparationCuttingJob.fromJson(job as Map<String, dynamic>))
        .toList();
