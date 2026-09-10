class ToolPhoto {
  ToolPhoto({required this.id, required this.position, required this.url});

  factory ToolPhoto.fromJson(Map<String, dynamic> json) => ToolPhoto(
        id: json['id'] as String,
        position: json['position'] as int,
        url: json['url'] as String,
      );

  final String id;
  final int position;

  /// Chemin relatif vers le proxy /media (voir backend app/core/storage.py)
  /// — toujours préfixer avec ApiConfig.baseUrl avant de l'utiliser dans
  /// Image.network (voir ApiConfig.mediaUrl).
  final String url;
}

class Tool {
  Tool({
    required this.id,
    required this.ownerId,
    required this.title,
    required this.description,
    required this.category,
    required this.pricePerDay,
    required this.depositAmount,
    required this.status,
    required this.city,
    required this.neighbourhood,
    required this.latitude,
    required this.longitude,
    required this.photos,
    this.distanceKm,
  });

  factory Tool.fromJson(Map<String, dynamic> json) => Tool(
        id: json['id'] as String,
        ownerId: json['owner_id'] as String,
        title: json['title'] as String,
        description: json['description'] as String?,
        category: json['category'] as String?,
        pricePerDay: (json['price_per_day'] as num?)?.toDouble(),
        depositAmount: (json['deposit_amount'] as num?)?.toDouble(),
        status: json['status'] as String,
        city: json['city'] as String,
        neighbourhood: json['neighbourhood'] as String?,
        latitude: (json['latitude'] as num).toDouble(),
        longitude: (json['longitude'] as num).toDouble(),
        photos: (json['photos'] as List<dynamic>? ?? [])
            .map((photo) => ToolPhoto.fromJson(photo as Map<String, dynamic>))
            .toList(),
        distanceKm: (json['distance_km'] as num?)?.toDouble(),
      );

  final String id;
  final String ownerId;
  final String title;
  final String? description;
  final String? category;
  final double? pricePerDay;
  final double? depositAmount;
  final String status;
  final String city;
  final String? neighbourhood;
  final double latitude;
  final double longitude;
  final List<ToolPhoto> photos;

  /// Présent uniquement dans les résultats de recherche par rayon.
  final double? distanceKm;
}
