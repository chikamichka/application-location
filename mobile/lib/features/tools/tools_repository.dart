import '../../core/api_client.dart';
import 'tool.dart';

class ToolsRepository {
  ToolsRepository({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  Future<Tool> createTool({
    required String title,
    required String city,
    required double latitude,
    required double longitude,
    String? description,
    String? category,
    double? pricePerDay,
    double? depositAmount,
    String? neighbourhood,
  }) async {
    final response = await _apiClient.post(
      '/tools',
      body: {
        'title': title,
        'city': city,
        'latitude': latitude,
        'longitude': longitude,
        if (description != null && description.isNotEmpty) 'description': description,
        if (category != null && category.isNotEmpty) 'category': category,
        if (pricePerDay != null) 'price_per_day': pricePerDay,
        if (depositAmount != null) 'deposit_amount': depositAmount,
        if (neighbourhood != null && neighbourhood.isNotEmpty) 'neighbourhood': neighbourhood,
      },
    );
    return Tool.fromJson(response as Map<String, dynamic>);
  }

  Future<Tool> getTool(String toolId) async {
    final response = await _apiClient.get('/tools/$toolId', withAuth: false);
    return Tool.fromJson(response as Map<String, dynamic>);
  }

  Future<List<Tool>> myTools() async {
    final response = await _apiClient.get('/tools/mine');
    return (response as List<dynamic>)
        .map((json) => Tool.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<void> deleteTool(String toolId) => _apiClient.delete('/tools/$toolId');

  Future<List<Tool>> search({
    String? keyword,
    String? category,
    DateTime? dateFrom,
    DateTime? dateTo,
    double? lat,
    double? lng,
    double? radiusKm,
  }) async {
    final query = <String, dynamic>{
      if (keyword != null && keyword.isNotEmpty) 'keyword': keyword,
      if (category != null && category.isNotEmpty) 'category': category,
      if (dateFrom != null) 'from': _formatDate(dateFrom),
      if (dateTo != null) 'to': _formatDate(dateTo),
      if (lat != null) 'lat': lat,
      if (lng != null) 'lng': lng,
      if (radiusKm != null) 'radius_km': radiusKm,
    };
    final response = await _apiClient.get('/tools/search', query: query, withAuth: false);
    return (response as List<dynamic>)
        .map((json) => Tool.fromJson(json as Map<String, dynamic>))
        .toList();
  }

  Future<ToolPhoto> uploadPhoto(String toolId, {
    required List<int> bytes,
    required String filename,
    required String contentType,
  }) async {
    final response = await _apiClient.postMultipart(
      '/tools/$toolId/photos',
      fieldName: 'file',
      bytes: bytes,
      filename: filename,
      contentType: contentType,
    );
    return ToolPhoto.fromJson(response as Map<String, dynamic>);
  }

  Future<void> deletePhoto(String toolId, String photoId) =>
      _apiClient.delete('/tools/$toolId/photos/$photoId');

  Future<void> setAvailability(
    String toolId, {
    required DateTime startDate,
    required DateTime endDate,
    required bool isBlocked,
  }) {
    return _apiClient.post(
      '/tools/$toolId/availability',
      body: {
        'start_date': _formatDate(startDate),
        'end_date': _formatDate(endDate),
        'is_blocked': isBlocked,
      },
    );
  }

  /// Renvoie l'ensemble des dates bloquées dans la plage [from, to].
  Future<Set<DateTime>> getBlockedDates(String toolId, {
    required DateTime from,
    required DateTime to,
  }) async {
    final response = await _apiClient.get(
      '/tools/$toolId/availability',
      query: {'from': _formatDate(from), 'to': _formatDate(to)},
      withAuth: false,
    );
    final days = (response as Map<String, dynamic>)['days'] as List<dynamic>;
    return days
        .where((day) => day['is_blocked'] == true)
        .map((day) => DateTime.parse(day['date'] as String))
        .toSet();
  }

  static String _formatDate(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }
}
