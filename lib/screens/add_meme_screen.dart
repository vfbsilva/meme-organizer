import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/meme_provider.dart';

class AddMemeScreen extends StatefulWidget {
  const AddMemeScreen({super.key});
  @override
  State<AddMemeScreen> createState() => _AddMemeScreenState();
}

class _AddMemeScreenState extends State<AddMemeScreen> {
  final _picker = ImagePicker();
  List<XFile> _images = [];
  final _captionCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _captionCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    final xfile = await _picker.pickImage(
      source: source,
      maxWidth: 1920,
      imageQuality: 85,
    );
    if (xfile != null) {
      setState(() => _images = [xfile]);
    }
  }

  Future<void> _pickMultiImage(ImageSource source) async {
    final xfiles = await _picker.pickMultiImage(
      maxWidth: 1920,
      imageQuality: 85,
    );
    if (xfiles.isNotEmpty) {
      setState(() => _images = xfiles);
    }
  }

  Future<void> _save() async {
    if (_images.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Escolha ao menos uma imagem')),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      final tags = _tagsCtrl.text
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList();

      final provider = context.read<MemeProvider>();
      final caption = _captionCtrl.text;

      await provider.addMemesBatch(
        _images
            .map((img) => (
                  sourceImage: img.path,
                  caption: caption,
                  tags: tags,
                ))
            .toList(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _images.length == 1
                  ? 'Meme adicionado!'
                  : '${_images.length} memes adicionados!',
            ),
            duration: const Duration(seconds: 2),
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Erro: $e')),
        );
      }
    }
  }

  void _removeImage(int index) {
    setState(() {
      _images.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isMulti = _images.length > 1;

    return Scaffold(
      appBar: AppBar(
        title: Text(isMulti
            ? 'Adicionar ${_images.length} memes'
            : 'Adicionar meme'),
        actions: [
          if (_images.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline),
              tooltip: 'Limpar seleção',
              onPressed: () => setState(() => _images = []),
            ),
        ],
      ),
      body: _saving
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (_images.isEmpty)
                  _buildEmptyImage(theme, colorScheme)
                else
                  Column(
                    children: [
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 3,
                          childAspectRatio: 1.0,
                          crossAxisSpacing: 4,
                          mainAxisSpacing: 4,
                        ),
                        itemCount: _images.length,
                        itemBuilder: (context, i) {
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: Image.file(
                                  File(_images[i].path),
                                  cacheWidth: 300,
                                  fit: BoxFit.cover,
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: Container(
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: InkWell(
                                    onTap: () => _removeImage(i),
                                    child: const Icon(Icons.close,
                                        color: Colors.white, size: 16),
                                  ),
                                ),
                              ),
                              if (i == 0 && isMulti)
                                Positioned(
                                  bottom: 2,
                                  left: 2,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: colorScheme.primary,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      '+${_images.length - 1}',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                              color: colorScheme.onPrimary),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      if (isMulti)
                        Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            '${_images.length} imagens — mesmas tags e legenda',
                            style: theme.textTheme.bodySmall
                                ?.copyWith(color: Colors.grey),
                          ),
                        ),
                    ],
                  ),
                const SizedBox(height: 16),
                TextField(
                  controller: _captionCtrl,
                  decoration: InputDecoration(
                    labelText: 'Legenda',
                    hintText: isMulti
                        ? 'Legenda para todos os memes…'
                        : 'Escreva algo engraçado…',
                    border: const OutlineInputBorder(),
                  ),
                  maxLines: 3,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tags',
                    hintText: 'ex: gatinho, piada, trabalho',
                    helperText: 'Separe por vírgulas — aplicadas a todos',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: _save,
                  icon: const Icon(Icons.save),
                  label: Text(isMulti
                      ? 'Salvar ${_images.length} memes'
                      : 'Salvar meme'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 48),
                  ),
                ),
              ],
            ),
      floatingActionButton: _images.isEmpty
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'gallery',
                  backgroundColor: colorScheme.primary,
                  onPressed: () => _pickMultiImage(ImageSource.gallery),
                  icon: const Icon(Icons.photo_library),
                  label: const Text('Galeria'),
                ),
                const SizedBox(height: 12),
                FloatingActionButton(
                  heroTag: 'camera',
                  onPressed: () => _pickImage(ImageSource.camera),
                  child: const Icon(Icons.camera_alt),
                ),
              ],
            )
          : null,
    );
  }

  Widget _buildEmptyImage(ThemeData theme, ColorScheme colorScheme) {
    return GestureDetector(
      onTap: () => _pickMultiImage(ImageSource.gallery),
      child: Container(
        height: 200,
        decoration: BoxDecoration(
          color: colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colorScheme.outline,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.add_photo_alternate_outlined, size: 48),
            const SizedBox(height: 8),
            Text('Escolha imagens',
                style: theme.textTheme.bodyMedium),
            const SizedBox(height: 4),
            Text(
              'Toque para abrir a galeria\nC\u00e2mera = 1 por vez',
              textAlign: TextAlign.center,
              style:
                  theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}