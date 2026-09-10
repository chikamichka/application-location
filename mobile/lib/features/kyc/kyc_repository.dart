import '../../core/api_client.dart';

class KycStartResult {
  KycStartResult({required this.verificationSessionId, required this.url});

  factory KycStartResult.fromJson(Map<String, dynamic> json) => KycStartResult(
        verificationSessionId: json['verification_session_id'] as String,
        url: json['url'] as String?,
      );

  final String verificationSessionId;
  final String? url;
}

class KycRepository {
  KycRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<KycStartResult> start() async {
    final response = await _apiClient.post('/kyc/start');
    return KycStartResult.fromJson(response as Map<String, dynamic>);
  }
}
