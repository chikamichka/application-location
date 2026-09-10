import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/auth_session.dart';
import '../../core/locale_controller.dart';
import '../../core/translation_extension.dart';
import '../../shared/widgets/app_snackbar.dart';
import '../kyc/kyc_repository.dart';
import '../kyc/kyc_webview_screen.dart';
import 'edit_profile_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isStartingKyc = false;

  ({String labelKey, IconData icon, Color color}) _kycVisuals(String status) {
    switch (status) {
      case 'verified':
        return (labelKey: 'kyc.status_verified', icon: Icons.verified, color: Colors.green);
      case 'pending':
        return (labelKey: 'kyc.status_pending', icon: Icons.hourglass_top, color: Colors.orange);
      case 'rejected':
        return (labelKey: 'kyc.status_rejected', icon: Icons.error_outline, color: Colors.red);
      default:
        return (
          labelKey: 'kyc.status_not_started',
          icon: Icons.help_outline,
          color: Colors.grey,
        );
    }
  }

  Future<void> _startKyc() async {
    setState(() => _isStartingKyc = true);
    try {
      final apiClient = context.read<ApiClient>();
      final result = await KycRepository(apiClient: apiClient).start();

      if (result.url == null) {
        if (!mounted) return;
        AppSnackbar.showError(context, context.tr('kyc.no_url_error'));
        return;
      }

      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => KycWebviewScreen(url: result.url!)),
      );

      if (!mounted) return;
      await context.read<AuthSession>().refreshProfile();
    } on ApiException catch (e) {
      if (!mounted) return;
      AppSnackbar.showError(context, context.tr(e.message));
    }
    catch (e) {
      // Filet de sécurité : une exception qui n'est pas une ApiException
      // (ex. erreur de parsing) restait auparavant totalement silencieuse.
      if (!mounted) return;
      AppSnackbar.showError(context, 'Erreur inattendue : $e');
      debugPrint('Erreur non-ApiException : $e');
    } finally {
      if (mounted) setState(() => _isStartingKyc = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthSession>().currentUser;
    final localeController = context.watch<LocaleController>();

    if (user == null) {
      return const Center(child: CircularProgressIndicator());
    }

    final kycVisuals = _kycVisuals(user.identityStatus);
    final canStartKyc = user.identityStatus == 'not_started' || user.identityStatus == 'rejected';

    return Scaffold(
      appBar: AppBar(
        title: Text(context.tr('profile.title')),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EditProfileScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Center(
            child: CircleAvatar(
              radius: 40,
              child: Text(
                '${user.firstName[0]}${user.lastName[0]}'.toUpperCase(),
                style: const TextStyle(fontSize: 28),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: Text(
              '${user.firstName} ${user.lastName}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          Center(child: Text(user.email, style: Theme.of(context).textTheme.bodyMedium)),
          const SizedBox(height: 24),
          Card(
            child: ListTile(
              leading: Icon(kycVisuals.icon, color: kycVisuals.color),
              title: Text(context.tr(kycVisuals.labelKey)),
              trailing: canStartKyc
                  ? TextButton(
                      onPressed: _isStartingKyc ? null : _startKyc,
                      child: _isStartingKyc
                          ? const SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(context.tr('kyc.start_button')),
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.location_city),
                  title: Text(context.tr('profile.city_label')),
                  subtitle: Text(user.city),
                ),
                ListTile(
                  leading: const Icon(Icons.phone),
                  title: Text(context.tr('profile.phone_label')),
                  subtitle: Text(user.phone?.isNotEmpty == true ? user.phone! : '—'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: ListTile(
              leading: const Icon(Icons.language),
              title: Text(context.tr('profile.language_label')),
              trailing: DropdownButton<Locale>(
                value: localeController.locale,
                underline: const SizedBox.shrink(),
                items: LocaleController.supportedLocales
                    .map(
                      (locale) => DropdownMenuItem(
                        value: locale,
                        child: Text(locale.languageCode.toUpperCase()),
                      ),
                    )
                    .toList(),
                onChanged: (locale) {
                  if (locale != null) localeController.setLocale(locale);
                },
              ),
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: () => context.read<AuthSession>().logout(),
            icon: const Icon(Icons.logout),
            label: Text(context.tr('auth.logout')),
          ),
        ],
      ),
    );
  }
}
