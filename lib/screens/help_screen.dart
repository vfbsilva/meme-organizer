import 'package:flutter/material.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    Widget item(IconData icon, String title, String desc) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon,
                  color: colorScheme.onPrimaryContainer, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: theme.textTheme.titleSmall
                          ?.copyWith(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(desc,
                      style: theme.textTheme.bodySmall
                          ?.copyWith(color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Como usar')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Organizador de Memes',
            style: theme.textTheme.titleLarge
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Text(
            'Gerencie sua coleção de memes com legendas, tags e favoritos.',
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 24),
          item(Icons.add_photo_alternate, 'Adicionar meme',
              'Toque no botão "Adicionar" e escolha uma imagem da galeria ou tire uma foto. Dê uma legenda e tags (separadas por vírgula).'),
          item(Icons.search, 'Buscar',
              'Toque na lupa e digite a legenda ou tag para encontrar memes.'),
          item(Icons.label_outline, 'Tags',
              'Toque no ícone de pasta para ver todas as tags. Toque em uma tag para filtrar os memes dela.'),
          item(Icons.favorite, 'Favoritar',
              'Toque em um meme para abrir os detalhes e toque no coração para favoritar. Favoritos aparecem com um coração vermelho no feed.'),
          item(Icons.share, 'Compartilhar',
              'Na tela de detalhes, toque no ícone de compartilhar para enviar o meme por WhatsApp, e-mail, etc.'),
          item(Icons.zoom_in, 'Zoom',
              'Na tela de detalhes, dê pinch (abrir/fechar os dedos) para dar zoom na imagem (até 4x).'),
          item(Icons.edit, 'Editar',
              'Na tela de detalhes, toque no lápis para editar a legenda ou tags do meme.'),
          item(Icons.delete_outline, 'Excluir',
              'Na tela de detalhes, toque no lixeira para excluir o meme (a imagem é apagada também).'),
          item(Icons.dark_mode, 'Tema escuro',
              'Toque na lua no topo para alternar entre tema claro e escuro.'),
          item(Icons.drag_handle, 'Reordenar manual',
              'Toque no ícone de ordenar (↑↓) e escolha "Manual". Os cards ficam com alça de arrastar - toque e arraste para reordenar. Toque no X para concluir.'),
          item(Icons.file_download, 'Exportar/Importar',
              'Toque no ícone de trocar (⇅) para exportar um ZIP com todo o acervo ou importar um backup existente.'),
          item(Icons.touch_app, 'Long press no feed',
              'Segure um card no feed para abrir ações rápidas: favoritar, compartilhar, editar ou excluir (com desfazer).'),
          const SizedBox(height: 32),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline,
                    color: colorScheme.primary, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Tudo fica salvo no seu celular. Nada vai para a internet — seus memes são só seus.',
                    style: theme.textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
