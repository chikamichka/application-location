import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_config.dart';
import '../../core/translation_extension.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/network_photo.dart';
import 'tool.dart';
import 'tools_repository.dart';

/// Fiche annonce publique — lecture seule (contrairement à ToolManageScreen,
/// réservée au propriétaire). Pas de bouton de réservation cette phase
/// (Phase 4).
class ToolDetailScreen extends StatefulWidget {
  const ToolDetailScreen({super.key, required this.toolId});

  final String toolId;

  @override
  State<ToolDetailScreen> createState() => _ToolDetailScreenState();
}

class _ToolDetailScreenState extends State<ToolDetailScreen> {
  late final ToolsRepository _repository;
  Tool? _tool;
  Set<DateTime> _blockedDates = {};
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _repository = ToolsRepository(apiClient: context.read<ApiClient>());
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final tool = await _repository.getTool(widget.toolId);
      final blocked = await _repository.getBlockedDates(
        widget.toolId,
        from: today,
        to: today.add(const Duration(days: 90)),
      );
      if (!mounted) return;
      setState(() {
        _tool = tool;
        _blockedDates = blocked;
      });
    } on ApiException catch (e) {
      setState(() => _errorMessage = context.tr(e.message));
    }
    catch (e) {
      // Filet de sécurité : une exception qui n'est pas une ApiException
      // (ex. erreur de parsing) restait auparavant totalement silencieuse.
      if (!mounted) return;
      AppSnackbar.showError(context, 'Erreur inattendue : $e');
      debugPrint('Erreur non-ApiException : $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_errorMessage != null || _tool == null) {
      return Scaffold(
        appBar: AppBar(),
        body: Center(child: Text(_errorMessage ?? context.tr('common.error_generic'))),
      );
    }

    final tool = _tool!;

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 240,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: tool.photos.isEmpty
                  ? Container(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      child: const Icon(Icons.handyman, size: 64),
                    )
                  : PageView.builder(
                      itemCount: tool.photos.length,
                      itemBuilder: (context, index) =>
                          NetworkPhoto(url: ApiConfig.mediaUrl(tool.photos[index].url)),
                    ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tool.title, style: Theme.of(context).textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    [tool.neighbourhood, tool.city].where((s) => s != null && s.isNotEmpty).join(', '),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  if (tool.pricePerDay != null)
                    Text(
                      '${tool.pricePerDay!.toStringAsFixed(0)}\$${context.tr('tools.per_day_suffix')}',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                  const SizedBox(height: 16),
                  if (tool.description != null && tool.description!.isNotEmpty) ...[
                    Text(tool.description!),
                    const SizedBox(height: 16),
                  ],
                  const Divider(),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.person_outline),
                    title: Text(context.tr('tools.detail_owner_label')),
                    // Le backend ne renvoie que owner_id (pas de nom) et il
                    // n'existe pas de endpoint public pour résoudre un profil
                    // par id — gap signalé dans le statut de fin de Phase 3,
                    // pas corrigé silencieusement ici (voir consignes du brief).
                    subtitle: Text(context.tr('tools.detail_owner_unavailable')),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.star_border),
                    title: Text(context.tr('tools.detail_no_reviews')),
                  ),
                  const Divider(),
                  Text(
                    context.tr('tools.availability_section'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  if (_blockedDates.isEmpty)
                    Text(context.tr('tools.blocked_dates_empty'))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (_blockedDates.toList()..sort())
                          .map(
                            (date) => Chip(
                              backgroundColor: Theme.of(context).colorScheme.errorContainer,
                              label: Text(
                                '${date.day.toString().padLeft(2, '0')}/'
                                '${date.month.toString().padLeft(2, '0')}',
                              ),
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
