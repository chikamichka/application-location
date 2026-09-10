import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_config.dart';
import '../../core/translation_extension.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../../shared/widgets/network_photo.dart';
import 'tool.dart';
import 'tools_repository.dart';

class ToolManageScreen extends StatefulWidget {
  const ToolManageScreen({super.key, required this.toolId});

  final String toolId;

  @override
  State<ToolManageScreen> createState() => _ToolManageScreenState();
}

class _ToolManageScreenState extends State<ToolManageScreen> {
  late final ToolsRepository _repository;

  Tool? _tool;
  Set<DateTime> _blockedDates = {};
  bool _isLoading = true;
  bool _isUploadingPhoto = false;

  static const int _softPhotoLimit = 8; // valeur par défaut backend (configurable côté serveur)

  @override
  void initState() {
    super.initState();
    _repository = ToolsRepository(apiClient: context.read<ApiClient>());
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    try {
      final now = DateTime.now();
      final tool = await _repository.getTool(widget.toolId);
      final blocked = await _repository.getBlockedDates(
        widget.toolId,
        from: DateTime(now.year, now.month, now.day),
        to: DateTime(now.year, now.month, now.day).add(const Duration(days: 90)),
      );
      if (!mounted) return;
      setState(() {
        _tool = tool;
        _blockedDates = blocked;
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
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnack(String message) {
    if (!mounted) return;
    AppSnackbar.showError(context, message);
  }

  Future<void> _addPhoto() async {
    final tool = _tool;
    if (tool == null) return;
    if (tool.photos.length >= _softPhotoLimit) {
      _showSnack(context.tr('tools.max_photos_reached'));
      return;
    }

    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery, imageQuality: 85);
    if (picked == null) return;

    setState(() => _isUploadingPhoto = true);
    try {
      final bytes = await picked.readAsBytes();
      final mimeType = picked.mimeType ?? _guessMimeType(picked.name);
      await _repository.uploadPhoto(
        widget.toolId,
        bytes: bytes,
        filename: picked.name,
        contentType: mimeType,
      );
      await _loadAll();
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
      if (mounted) setState(() => _isUploadingPhoto = false);
    }
  }

  String _guessMimeType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'image/jpeg';
  }

  Future<void> _deletePhoto(ToolPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        content: Text(context.tr('tools.delete_photo_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(context.tr('common.cancel')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(context.tr('common.delete')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _repository.deletePhoto(widget.toolId, photo.id);
      await _loadAll();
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
    }
  }

  Future<void> _pickRangeAndSetAvailability({required bool isBlocked}) async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final range = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
    );
    if (range == null) return;

    try {
      await _repository.setAvailability(
        widget.toolId,
        startDate: range.start,
        endDate: range.end,
        isBlocked: isBlocked,
      );
      await _loadAll();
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
    }
  }

  @override
  Widget build(BuildContext context) {
    final tool = _tool;

    return Scaffold(
      appBar: AppBar(title: Text(context.tr('tools.manage_title'))),
      body: _isLoading || tool == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadAll,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text(tool.title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        context.tr('tools.photos_section'),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text('${tool.photos.length} ${context.tr('tools.photos_of_max')}'),
                    ],
                  ),
                  const SizedBox(height: 8),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                    ),
                    itemCount: tool.photos.length + 1,
                    itemBuilder: (context, index) {
                      if (index == tool.photos.length) {
                        return _AddPhotoTile(
                          isUploading: _isUploadingPhoto,
                          onTap: _isUploadingPhoto ? null : _addPhoto,
                          label: context.tr('tools.add_photo'),
                        );
                      }
                      final photo = tool.photos[index];
                      return _PhotoTile(photo: photo, onDelete: () => _deletePhoto(photo));
                    },
                  ),
                  const SizedBox(height: 24),
                  Text(
                    context.tr('tools.availability_section'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: () => _pickRangeAndSetAvailability(isBlocked: true),
                        child: Text(context.tr('tools.block_dates_button')),
                      ),
                      OutlinedButton(
                        onPressed: () => _pickRangeAndSetAvailability(isBlocked: false),
                        child: Text(context.tr('tools.unblock_dates_button')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (_blockedDates.isEmpty)
                    Text(context.tr('tools.blocked_dates_empty'))
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: (_blockedDates.toList()..sort())
                          .map(
                            (date) => Chip(
                              label: Text(
                                '${date.day.toString().padLeft(2, '0')}/'
                                '${date.month.toString().padLeft(2, '0')}/'
                                '${date.year}',
                              ),
                            ),
                          )
                          .toList(),
                    ),
                ],
              ),
            ),
    );
  }
}

class _AddPhotoTile extends StatelessWidget {
  const _AddPhotoTile({required this.isUploading, required this.onTap, required this.label});

  final bool isUploading;
  final VoidCallback? onTap;
  final String label;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).colorScheme.outline),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Center(
          child: isUploading
              ? const CircularProgressIndicator()
              : Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_a_photo_outlined),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({required this.photo, required this.onDelete});

  final ToolPhoto photo;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        NetworkPhoto(
          url: ApiConfig.mediaUrl(photo.url),
          borderRadius: BorderRadius.circular(8),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: GestureDetector(
            onTap: onDelete,
            child: const CircleAvatar(
              radius: 12,
              backgroundColor: Colors.black54,
              child: Icon(Icons.close, size: 14, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }
}
