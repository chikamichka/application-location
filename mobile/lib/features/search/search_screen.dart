import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_config.dart';
import '../../core/translation_extension.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/network_photo.dart';
import '../tools/tool.dart';
import '../tools/tool_detail_screen.dart';
import '../tools/tools_repository.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  late final ToolsRepository _repository;

  final _keywordController = TextEditingController();
  final _categoryController = TextEditingController();

  DateTimeRange? _dateRange;
  bool _searchNearby = false;
  bool _isSearching = false;
  List<Tool> _results = [];
  bool _hasSearchedOnce = false;

  @override
  void initState() {
    super.initState();
    _repository = ToolsRepository(apiClient: context.read<ApiClient>());
    _runSearch();
  }

  @override
  void dispose() {
    _keywordController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppSnackbar.showError(context, message);
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final range = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (range != null) setState(() => _dateRange = range);
  }

  Future<void> _runSearch() async {
    setState(() => _isSearching = true);

    double? lat;
    double? lng;

    // Refuser la permission de géoloc ne doit jamais bloquer la recherche —
    // on retombe simplement sur une recherche sans filtre de distance
    // (brief 4.6 : "ne pas bloquer l'utilisateur qui refuse la permission").
    if (_searchNearby) {
      try {
        final serviceEnabled = await Geolocator.isLocationServiceEnabled();
        var permission = await Geolocator.checkPermission();
        if (permission == LocationPermission.denied) {
          permission = await Geolocator.requestPermission();
        }
        final permissionGranted = permission == LocationPermission.always ||
            permission == LocationPermission.whileInUse;

        if (serviceEnabled && permissionGranted) {
          final position = await Geolocator.getCurrentPosition(
            locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
          );
          lat = position.latitude;
          lng = position.longitude;
        } else {
          if (!mounted) return;
          _showSnack(context.tr('tools.location_permission_denied'));
        }
      } catch (_) {
        if (!mounted) return;
        _showSnack(context.tr('tools.location_permission_denied'));
      }
    }

    if (!mounted) return;

    try {
      final results = await _repository.search(
        keyword: _keywordController.text.trim(),
        category: _categoryController.text.trim(),
        dateFrom: _dateRange?.start,
        dateTo: _dateRange?.end,
        lat: lat,
        lng: lng,
        radiusKm: lat != null ? 50 : null,
      );
      if (!mounted) return;
      setState(() {
        _results = results;
        _hasSearchedOnce = true;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      _showSnack(context.tr(e.message));
    }
    catch (e) {
      // Filet de sécurité : une exception qui n'est pas une ApiException
      // (ex. erreur de parsing) restait auparavant totalement silencieuse.
      if (!mounted) return;
      AppSnackbar.showError(context, 'Erreur inattendue : $e');
      debugPrint('Erreur non-ApiException : $e');
    } finally {
      if (mounted) setState(() => _isSearching = false);
    }
  }

  void _clearFilters() {
    setState(() {
      _keywordController.clear();
      _categoryController.clear();
      _dateRange = null;
      _searchNearby = false;
    });
    _runSearch();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('search.title'))),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                TextField(
                  controller: _keywordController,
                  decoration: InputDecoration(
                    hintText: context.tr('search.keyword_hint'),
                    prefixIcon: const Icon(Icons.search),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _runSearch(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _categoryController,
                  decoration: InputDecoration(
                    labelText: context.tr('search.category_filter'),
                    isDense: true,
                    border: const OutlineInputBorder(),
                  ),
                  onSubmitted: (_) => _runSearch(),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.date_range, size: 18),
                      label: Text(
                        _dateRange == null
                            ? context.tr('search.select_dates')
                            : '${_dateRange!.start.day}/${_dateRange!.start.month} '
                                '→ ${_dateRange!.end.day}/${_dateRange!.end.month}',
                      ),
                      onPressed: _pickDateRange,
                    ),
                    FilterChip(
                      avatar: const Icon(Icons.my_location, size: 18),
                      label: Text(context.tr('search.nearby_filter')),
                      selected: _searchNearby,
                      onSelected: (value) => setState(() => _searchNearby = value),
                    ),
                    TextButton(
                      onPressed: _clearFilters,
                      child: Text(context.tr('search.clear_filters')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isSearching ? null : _runSearch,
                    child: _isSearching
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(context.tr('search.title')),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: !_hasSearchedOnce && _isSearching
                ? const Center(child: CircularProgressIndicator())
                : _results.isEmpty
                    ? Center(child: Text(context.tr('search.no_results')))
                    : ListView.builder(
                        padding: const EdgeInsets.all(12),
                        itemCount: _results.length,
                        itemBuilder: (context, index) {
                          final tool = _results[index];
                          final thumbnail = tool.photos.isNotEmpty ? tool.photos.first : null;
                          return Card(
                            child: ListTile(
                              contentPadding: const EdgeInsets.all(10),
                              leading: SizedBox(
                                width: 60,
                                height: 60,
                                child: thumbnail != null
                                    ? NetworkPhoto(
                                        url: ApiConfig.mediaUrl(thumbnail.url),
                                        borderRadius: BorderRadius.circular(10),
                                      )
                                    : ClipRRect(
                                        borderRadius: BorderRadius.circular(10),
                                        child: Container(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .surfaceContainerHighest,
                                          child: const Icon(Icons.handyman),
                                        ),
                                      ),
                              ),
                              title: Text(
                                tool.title,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                              subtitle: Text(
                                [
                                  if (tool.pricePerDay != null)
                                    '${tool.pricePerDay!.toStringAsFixed(0)}\$'
                                        '${context.tr('tools.per_day_suffix')}',
                                  if (tool.distanceKm != null)
                                    '${tool.distanceKm!.toStringAsFixed(1)} '
                                        '${context.tr('search.distance_km_suffix')}',
                                ].join(' · '),
                              ),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => ToolDetailScreen(toolId: tool.id),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
