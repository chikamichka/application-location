import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/translation_extension.dart';
import '../../shared/widgets/app_snackbar.dart';
import 'tools_repository.dart';

class CreateToolScreen extends StatefulWidget {
  const CreateToolScreen({super.key});

  @override
  State<CreateToolScreen> createState() => _CreateToolScreenState();
}

class _CreateToolScreenState extends State<CreateToolScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _categoryController = TextEditingController();
  final _priceController = TextEditingController();
  final _depositController = TextEditingController();
  final _cityController = TextEditingController();
  final _neighbourhoodController = TextEditingController();

  double? _latitude;
  double? _longitude;
  bool _isLocating = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _categoryController.dispose();
    _priceController.dispose();
    _depositController.dispose();
    _cityController.dispose();
    _neighbourhoodController.dispose();
    super.dispose();
  }

  Future<void> _useCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!mounted) return;
      if (!serviceEnabled) {
        _showError(context.tr('tools.location_permission_denied'));
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (!mounted) return;
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _showError(context.tr('tools.location_permission_denied'));
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium),
      );
      if (!mounted) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
      });
    } finally {
      if (mounted) setState(() => _isLocating = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    AppSnackbar.showError(context, message);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_latitude == null || _longitude == null) {
      _showError(context.tr('tools.location_required'));
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final repository = ToolsRepository(apiClient: context.read<ApiClient>());
      final tool = await repository.createTool(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _categoryController.text.trim(),
        pricePerDay: double.tryParse(_priceController.text.trim()),
        depositAmount: double.tryParse(_depositController.text.trim()),
        city: _cityController.text.trim(),
        neighbourhood: _neighbourhoodController.text.trim(),
        latitude: _latitude!,
        longitude: _longitude!,
      );

      if (!mounted) return;
      AppSnackbar.showSuccess(context, context.tr('tools.create_success'));
      // On revient à "Mes annonces" (pop) plutôt que de remplacer cet écran
      // par ToolManageScreen (pushReplacement) : MyToolsScreen attend la fin
      // de cette page (`await ... push(...)`) pour savoir quand recharger sa
      // liste. Un pushReplacement terminait cet await immédiatement — AVANT
      // même l'ajout de photos — d'où une vignette périmée dans la liste.
      // En renvoyant le Tool créé via pop(), MyToolsScreen peut enchaîner
      // lui-même vers ToolManageScreen et recharger au bon moment.
      Navigator.of(context).pop(tool);
    } on ApiException catch (e) {
      _showError(context.tr(e.message));
    }
    catch (e) {
      // Filet de sécurité : une exception qui n'est pas une ApiException
      // (ex. erreur de parsing) restait auparavant totalement silencieuse.
      if (!mounted) return;
      AppSnackbar.showError(context, 'Erreur inattendue : $e');
      debugPrint('Erreur non-ApiException : $e');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('tools.create_title'))),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titleController,
                  decoration: InputDecoration(labelText: context.tr('tools.title_label')),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? context.tr('common.field_required')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _categoryController,
                  decoration: InputDecoration(labelText: context.tr('tools.category_label')),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _descriptionController,
                  maxLines: 4,
                  decoration: InputDecoration(labelText: context.tr('tools.description_label')),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _priceController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: context.tr('tools.price_label')),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _depositController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(labelText: context.tr('tools.deposit_label')),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _cityController,
                  decoration: InputDecoration(labelText: context.tr('tools.city_label')),
                  validator: (value) => (value == null || value.trim().isEmpty)
                      ? context.tr('common.field_required')
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _neighbourhoodController,
                  decoration: InputDecoration(labelText: context.tr('tools.neighbourhood_label')),
                ),
                const SizedBox(height: 16),
                OutlinedButton.icon(
                  onPressed: _isLocating ? null : _useCurrentLocation,
                  icon: _isLocating
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                  label: Text(
                    _latitude != null
                        ? '${_latitude!.toStringAsFixed(4)}, ${_longitude!.toStringAsFixed(4)}'
                        : context.tr('tools.use_current_location'),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _isSubmitting ? null : _submit,
                  child: _isSubmitting
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(context.tr('tools.create_button')),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
