import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api_client.dart';
import '../../core/api_config.dart';
import '../../core/translation_extension.dart';
import '../../shared/widgets/network_photo.dart';
import 'create_tool_screen.dart';
import 'tool.dart';
import 'tool_manage_screen.dart';
import 'tools_repository.dart';

class MyToolsScreen extends StatefulWidget {
  const MyToolsScreen({super.key});

  @override
  State<MyToolsScreen> createState() => _MyToolsScreenState();
}

class _MyToolsScreenState extends State<MyToolsScreen> {
  late final ToolsRepository _repository;
  late Future<List<Tool>> _toolsFuture;

  @override
  void initState() {
    super.initState();
    _repository = ToolsRepository(apiClient: context.read<ApiClient>());
    _toolsFuture = _repository.myTools();
  }

  void _reload() {
    setState(() => _toolsFuture = _repository.myTools());
  }

  String _statusLabel(BuildContext context, String status) {
    switch (status) {
      case 'published':
        return context.tr('tools.status_published');
      case 'deleted':
        return context.tr('tools.status_deleted');
      default:
        return context.tr('tools.status_draft');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('tools.my_tools_title'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final createdTool = await Navigator.of(context).push<Tool>(
            MaterialPageRoute(builder: (_) => const CreateToolScreen()),
          );
          _reload();

          // L'annonce vient d'être créée (formulaire de base seulement) —
          // on enchaîne directement vers l'écran de gestion pour ajouter
          // photos/disponibilités, et on recharge à nouveau au retour.
          if (createdTool != null && context.mounted) {
            await Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => ToolManageScreen(toolId: createdTool.id)),
            );
            _reload();
          }
        },
        icon: const Icon(Icons.add),
        label: Text(context.tr('tools.create_new')),
      ),
      body: RefreshIndicator(
        onRefresh: () async => _reload(),
        child: FutureBuilder<List<Tool>>(
          future: _toolsFuture,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError) {
              return ListView(
                children: [
                  const SizedBox(height: 80),
                  Center(child: Text(context.tr('common.error_generic'))),
                ],
              );
            }
            final tools = snapshot.data ?? [];
            if (tools.isEmpty) {
              return ListView(
                children: [
                  const SizedBox(height: 80),
                  Center(child: Text(context.tr('tools.my_tools_empty'))),
                ],
              );
            }
            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: tools.length,
              itemBuilder: (context, index) {
                final tool = tools[index];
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
                                color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                child: const Icon(Icons.handyman),
                              ),
                            ),
                    ),
                    title: Text(tool.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                    subtitle: Text(_statusLabel(context, tool.status)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => ToolManageScreen(toolId: tool.id)),
                      );
                      _reload();
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}
