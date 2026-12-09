import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../main.dart';
import '../models/fedelta_card.dart';
import '../services/database_helper.dart';
import '../widgets/card_crop_dialog.dart';
import '../widgets/oneapp_top_header.dart';

class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  final ImagePicker _picker = ImagePicker();
  List<FedeltaCard> _cards = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  Future<void> _loadCards() async {
    final list = await DatabaseHelper.instance.getAllCards();
    if (!mounted) return;
    setState(() {
      _cards = list;
      _loading = false;
    });
  }

  Future<void> _onReorderCards(int oldIndex, int newIndex) async {
    if (newIndex > oldIndex) {
      newIndex -= 1;
    }
    if (oldIndex == newIndex) return;

    final updated = List<FedeltaCard>.from(_cards);
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex, moved);

    setState(() {
      _cards = updated;
    });

    await DatabaseHelper.instance.updateCardsOrder(updated);
  }

  Future<void> _confermaEliminaCard(FedeltaCard card) async {
    if (card.id == null) return;
    final conferma = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Conferma eliminazione'),
        content: Text(
          card.nome.trim().isEmpty
              ? 'Vuoi davvero eliminare questa card?'
              : 'Vuoi davvero eliminare la card "${card.nome}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annulla'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: kAppDanger,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Elimina'),
          ),
        ],
      ),
    );

    if (conferma == true) {
      await DatabaseHelper.instance.deleteCard(card.id!);
      await _loadCards();
    }
  }

  Future<File?> _risolviFileImmagine(String rawPath) async {
    if (kIsWeb || rawPath.trim().isEmpty) return null;
    final direct = File(rawPath);
    if (await direct.exists()) return direct;

    final fileName = p.basename(rawPath);
    if (fileName.isEmpty) return null;
    final appDir = await getApplicationDocumentsDirectory();
    final candidate = File(p.join(appDir.path, 'cards_ritagliate', fileName));
    if (await candidate.exists()) return candidate;
    return null;
  }

  Future<void> _aggiungiCartaDialog() async {
    final nomeCtrl = TextEditingController();
    final codiceCtrl = TextEditingController();
    String? pickedPath;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Nuova Carta Fedeltà'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nomeCtrl,
                decoration: const InputDecoration(labelText: 'Nome carta / negozio'),
              ),
              TextField(
                controller: codiceCtrl,
                decoration: const InputDecoration(labelText: 'Numero / codice'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final img = await _picker.pickImage(
                    source: ImageSource.gallery,
                    imageQuality: 100,
                  );
                  if (img == null) return;
                  String chosen = img.path;
                  if (!kIsWeb && mounted) {
                    final cropped = await Navigator.of(context).push<String>(
                      MaterialPageRoute(
                        builder: (_) => CardCropDialog(imageFile: File(img.path)),
                      ),
                    );
                    if (cropped != null && cropped.isNotEmpty) {
                      chosen = cropped;
                    }
                  }
                  setDialogState(() => pickedPath = chosen);
                },
                icon: const Icon(Icons.crop),
                label: Text(
                  pickedPath == null
                      ? 'Scegli e ritaglia foto (opzionale)'
                      : 'Foto ritagliata pronta',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
            ElevatedButton(
              onPressed: () async {
                if (nomeCtrl.text.trim().isEmpty) return;
                await DatabaseHelper.instance.insertCard(
                  FedeltaCard(
                    nome: nomeCtrl.text.trim(),
                    codice: codiceCtrl.text.trim(),
                    imagePath: pickedPath,
                    sortOrder: _cards.length,
                  ),
                );
                if (ctx.mounted) Navigator.pop(ctx);
                await _loadCards();
              },
              child: const Text('Salva'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _cambiaImmagineCarta(FedeltaCard card, ImageSource source) async {
    final img = await _picker.pickImage(source: source, imageQuality: 100);
    if (img == null || card.id == null) return;

    String finalPath = img.path;
    if (!kIsWeb && mounted) {
      final croppedPath = await Navigator.of(context).push<String>(
        MaterialPageRoute(
          builder: (_) => CardCropDialog(imageFile: File(img.path)),
        ),
      );
      if (croppedPath != null && croppedPath.isNotEmpty) {
        finalPath = croppedPath;
      }
    }

    if (!kIsWeb) {
      imageCache.evict(FileImage(File(finalPath)));
      imageCache.clearLiveImages();
    }

    await DatabaseHelper.instance.updateCard(
      card.copyWith(imagePath: finalPath),
    );
    await _loadCards();
  }

  Future<void> _ritagliaCardEsistente(FedeltaCard card) async {
    if (kIsWeb) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Su Web il ritaglio locale non è supportato: esegui su Windows/Android.'),
          ),
        );
      }
      return;
    }

    if (card.imagePath == null || card.imagePath!.trim().isEmpty) {
      _mostraOpzioniImmagine(card);
      return;
    }

    final file = await _risolviFileImmagine(card.imagePath!);
    if (file == null || !await file.exists()) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Immagine non trovata sul disco. Scegline una nuova.'),
          ),
        );
      }
      _mostraOpzioniImmagine(card);
      return;
    }

    if (!mounted) return;
    final croppedPath = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => CardCropDialog(imageFile: file),
      ),
    );
    if (croppedPath == null || croppedPath.isEmpty) return;

    imageCache.evict(FileImage(File(croppedPath)));
    imageCache.clearLiveImages();

    if (card.id != null) {
      await DatabaseHelper.instance.updateCard(
        card.copyWith(imagePath: croppedPath),
      );
      await _loadCards();
    }
  }

  void _mostraOpzioniImmagine(FedeltaCard card) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!kIsWeb && card.imagePath != null && card.imagePath!.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.crop, color: kAppPrimary),
                title: const Text('Ritaglia immagine attuale'),
                onTap: () {
                  Navigator.pop(ctx);
                  _ritagliaCardEsistente(card);
                },
              ),
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt, color: kAppPrimary),
                title: const Text('Scatta foto e ritaglia'),
                onTap: () {
                  Navigator.pop(ctx);
                  _cambiaImmagineCarta(card, ImageSource.camera);
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: kAppPrimary),
              title: const Text('Scegli da galleria e ritaglia'),
              onTap: () {
                Navigator.pop(ctx);
                _cambiaImmagineCarta(card, ImageSource.gallery);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullResImage(String path, {BoxFit fit = BoxFit.contain, double? width, double? height}) {
    if (kIsWeb) {
      return Image.network(
        path,
        key: ValueKey(path),
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => const Icon(Icons.credit_card, size: 48, color: kAppPrimary),
      );
    }
    return Image.file(
      File(path),
      key: ValueKey(path),
      width: width,
      height: height,
      fit: fit,
      filterQuality: FilterQuality.high,
      errorBuilder: (_, __, ___) => const Icon(Icons.credit_card, size: 48, color: kAppPrimary),
    );
  }

  Widget _buildCardPreview(FedeltaCard card) {
    if (card.imagePath == null || card.imagePath!.isEmpty) {
      return const Icon(Icons.credit_card, size: 36, color: kAppPrimary);
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: _buildFullResImage(
        card.imagePath!,
        width: 56,
        height: 40,
        fit: BoxFit.cover,
      ),
    );
  }

  Future<void> _visualizzaCartaNitida(FedeltaCard card) async {
    await showDialog(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Colors.black,
        child: Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            foregroundColor: Colors.white,
            title: Text(card.nome),
            actions: [
              IconButton(
                icon: const Icon(Icons.crop),
                tooltip: 'Ritaglia card',
                onPressed: () {
                  Navigator.pop(ctx);
                  _ritagliaCardEsistente(card);
                },
              ),
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: card.imagePath == null || card.imagePath!.isEmpty
                    ? const Center(
                        child: Text(
                          'Nessuna immagine associata a questa card',
                          style: TextStyle(color: Colors.white70),
                        ),
                      )
                    : InteractiveViewer(
                        minScale: 0.8,
                        maxScale: 5.0,
                        child: Center(
                          child: _buildFullResImage(
                            card.imagePath!,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
              ),
              if (card.codice.isNotEmpty)
                Container(
                  width: double.infinity,
                  color: Colors.grey.shade900,
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: SelectableText(
                    'Codice: ${card.codice}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(subtitle: 'Card'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _aggiungiCartaDialog,
        icon: const Icon(Icons.add),
        label: const Text('Nuova Card'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kAppPrimary))
          : _cards.isEmpty
              ? const Center(child: Text('Nessuna carta salvata'))
              : ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 90),
                  itemCount: _cards.length,
                  onReorder: _onReorderCards,
                  itemBuilder: (ctx, i) {
                    final card = _cards[i];
                    return Card(
                      key: ValueKey('card_${card.id ?? i}'),
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () => _visualizzaCartaNitida(card),
                        leading: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ReorderableDragStartListener(
                              index: i,
                              child: const Padding(
                                padding: EdgeInsets.only(right: 8),
                                child: Icon(Icons.drag_handle, color: Colors.black54),
                              ),
                            ),
                            _buildCardPreview(card),
                          ],
                        ),
                        title: Text(card.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(card.codice.isEmpty ? 'Nessun codice' : card.codice),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.crop, color: kAppPrimary),
                              tooltip: 'Ritaglia card',
                              onPressed: () => _ritagliaCardEsistente(card),
                            ),
                            if (card.id != null)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: kAppDanger),
                                tooltip: 'Elimina card',
                                onPressed: () => _confermaEliminaCard(card),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
