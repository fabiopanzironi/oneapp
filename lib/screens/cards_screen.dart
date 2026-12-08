import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import '../main.dart';
import '../models/fedelta_card.dart';
import '../services/database_helper.dart';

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

  Future<void> _aggiungiCartaDialog() async {
    final nomeCtrl = TextEditingController();
    final codiceCtrl = TextEditingController();

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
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
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadCards();
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
  }

  Future<void> _cambiaImmagineCarta(FedeltaCard card, ImageSource source) async {
    final img = await _picker.pickImage(source: source, imageQuality: 100);
    if (img == null || card.id == null) return;
    await DatabaseHelper.instance.updateCard(
      FedeltaCard(
        id: card.id,
        nome: card.nome,
        codice: card.codice,
        imagePath: img.path,
      ),
    );
    await _loadCards();
  }

  void _mostraOpzioniImmagine(FedeltaCard card) {
    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!kIsWeb)
              ListTile(
                leading: const Icon(Icons.camera_alt, color: kAppPrimary),
                title: const Text('Scatta foto'),
                onTap: () {
                  Navigator.pop(ctx);
                  _cambiaImmagineCarta(card, ImageSource.camera);
                },
              ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: kAppPrimary),
              title: const Text('Scegli da galleria'),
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
        width: width,
        height: height,
        fit: fit,
        filterQuality: FilterQuality.high,
        errorBuilder: (_, __, ___) => const Icon(Icons.credit_card, size: 48, color: kAppPrimary),
      );
    }
    return Image.file(
      File(path),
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
                icon: const Icon(Icons.edit),
                tooltip: 'Modifica carta',
                onPressed: () {
                  Navigator.pop(ctx);
                  _modificaCartaDialog(card);
                },
              ),
              IconButton(
                icon: const Icon(Icons.image),
                tooltip: 'Cambia immagine',
                onPressed: () {
                  Navigator.pop(ctx);
                  _mostraOpzioniImmagine(card);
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

  Future<void> _modificaCartaDialog(FedeltaCard card) async {
    final nomeCtrl = TextEditingController(text: card.nome);
    final codiceCtrl = TextEditingController(text: card.codice);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifica Carta Fedeltà'),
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
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla')),
          ElevatedButton(
            onPressed: () async {
              if (nomeCtrl.text.trim().isEmpty || card.id == null) return;
              await DatabaseHelper.instance.updateCard(
                FedeltaCard(
                  id: card.id,
                  nome: nomeCtrl.text.trim(),
                  codice: codiceCtrl.text.trim(),
                  imagePath: card.imagePath,
                ),
              );
              if (ctx.mounted) Navigator.pop(ctx);
              await _loadCards();
            },
            child: const Text('Salva'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Card')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _aggiungiCartaDialog,
        icon: const Icon(Icons.add),
        label: const Text('Nuova Card'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: kAppPrimary))
          : _cards.isEmpty
              ? const Center(child: Text('Nessuna carta salvata'))
              : ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: _cards.length,
                  itemBuilder: (ctx, i) {
                    final card = _cards[i];
                    return Card(
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () => _visualizzaCartaNitida(card),
                        leading: _buildCardPreview(card),
                        title: Text(card.nome, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text(card.codice.isEmpty ? 'Nessun codice' : card.codice),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.visibility, color: kAppPrimary),
                              tooltip: 'Visualizza immagine nitida',
                              onPressed: () => _visualizzaCartaNitida(card),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit, color: kAppPrimary),
                              tooltip: 'Modifica carta',
                              onPressed: () => _modificaCartaDialog(card),
                            ),
                            IconButton(
                              icon: const Icon(Icons.image, color: kAppPrimary),
                              tooltip: 'Cambia immagine',
                              onPressed: () => _mostraOpzioniImmagine(card),
                            ),
                            if (card.id != null)
                              IconButton(
                                icon: const Icon(Icons.delete_outline, color: kAppDanger),
                                onPressed: () async {
                                  await DatabaseHelper.instance.deleteCard(card.id!);
                                  await _loadCards();
                                },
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