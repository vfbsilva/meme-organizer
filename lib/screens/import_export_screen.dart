import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';
import '../providers/meme_provider.dart';

class ImportExportScreen extends StatefulWidget {
  const ImportExportScreen({super.key});
  @override
  State<ImportExportScreen> createState() => _ImportExportScreenState();
}

class _ImportExportScreenState extends State<ImportExportScreen> {
  bool _busy = false;
  String _status = '';

  void _snack(String msg) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  Future<void> _export() async {
    final provider = context.read<MemeProvider>();
    if (provider.memes.isEmpty) {
      _snack('Nenhum meme para exportar. Adicione memes primeiro.');
      return;
    }
    setState(() {
      _busy = true;
      _status = 'Exportando…';
    });
    try {
      final path = await provider.exportArchive();
      if (mounted) {
        _snack('Exportado! Enviando…');
        await Share.shareXFiles(
          [XFile(path)],
          subject: 'Meme Organizer Export',
          text: 'Acervo de memes exportado',
        );
      }
    } catch (e) {
      _snack('Erro ao exportar: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  Future<void> _import() async {
    final provider = context.read<MemeProvider>();
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
    );
    if (result == null || result.files.isEmpty) return;
    final path = result.files.single.path;
    if (path == null) return;
    setState(() {
      _busy = true;
      _status = 'Importando…';
    });
    try {
      await provider.importArchive(path);
      _snack('Importado com sucesso!');
    } catch (e) {
      _snack('Erro ao importar: $e');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _status = '';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<MemeProvider>();
    final memes = provider.memes;
    final tags = provider.allTags;

    return Scaffold(
      appBar: AppBar(title: const Text('Importar / Exportar')),
      body: _busy
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 16),
                  Text(_status, style: theme.textTheme.bodyLarge),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Seu acervo',
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        _stat(theme, 'Memes', memes.length.toString()),
                        _stat(theme, 'Tags', tags.length.toString()),
                        _stat(
                            theme,
                            'Favoritos',
                            memes
                                .where((m) => m.favorite)
                                .length
                                .toString()),
                        _stat(theme, 'Tamanho das imagens',
                            provider.totalSizeLabel),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.file_download,
                        color: Colors.orange),
                    title: const Text('Exportar acervo'),
                    subtitle: const Text(
                      'Gera um ZIP com todas as imagens, legendas, tags e ordem. '
                      'Para guardar, enviar ou migrar de aparelho.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: memes.isEmpty ? null : _export,
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.file_upload, color: Colors.blue),
                    title: const Text('Importar acervo'),
                    subtitle: const Text(
                      'Escolha um ZIP exportado pelo Meme Organizer. '
                      'Os memes são adicionados ao seu acervo atual.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _import,
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Como funciona',
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        _help(
                            theme,
                            'Export',
                            'Copia todas as imagens para um ZIP junto com o '
                            'memes.json (legendas, tags, datas) e '
                            'tag_order.json (ordem das tags). O arquivo é '
                            'compartilhado pra você salvar ou enviar.'),
                        const SizedBox(height: 8),
                        _help(
                            theme,
                            'Import',
                            'Você escolhe um ZIP exportado e o app extrai '
                            'tudo, copia as imagens e adiciona os memes '
                            'ao seu acervo atual. Tags e ordem são '
                            'restauradas também.'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _stat(ThemeData theme, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text(
              value,
              style:
                 theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _help(ThemeData theme, String term, String desc) {
    return RichText(
      text: TextSpan(
        style: theme.textTheme.bodySmall,
        children: [
          TextSpan(
            text: '$term: ',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
          TextSpan(text: desc),
        ],
      ),
    );
  }
}