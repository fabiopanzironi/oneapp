import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import 'package:open_filex/open_filex.dart';
import '../../services/attachments/card_file_actions.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../app/app_colors.dart';
import '../../models/fedelta_card.dart';
import '../../services/database/database_helper.dart';
import '../../widgets/cards/card_crop_dialog.dart';
import '../../widgets/common/oneapp_top_header.dart';

part 'card_edit_dialogs.dart';
part 'card_image_actions.dart';
part 'card_image_widgets.dart';
part 'card_layout.dart';


Future<void> _deleteUnusedManagedFiles(Iterable<String> paths) async {
  if (kIsWeb) return;
  try {
    final db = DatabaseHelper.instance;
    final all = [...await db.getAllCards(), ...await db.getAllCards(documents: true)];
    final used = all.expand((card) => card.attachments).map(p.normalize).toSet();
    final usedNames = used.map(p.basename).toSet();
    final dir = (await getApplicationDocumentsDirectory()).path;
    final roots = ['documenti', 'cards_ritagliate'].map((name) => p.normalize(p.join(dir, name)));
    for (final path in paths) {
      final candidate = p.normalize(path);
      if (used.contains(candidate) || usedNames.contains(p.basename(candidate)) || !roots.any((root) => p.isWithin(root, candidate))) continue;
      try {
        final file = File(candidate);
        if (await file.exists()) await file.delete();
      } catch (_) {}
    }
  } catch (_) {} // Keep files rather than delete if references cannot be checked.
}

class CardsScreen extends StatefulWidget {
  final bool documents;
  const CardsScreen({super.key, this.documents = false});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

abstract class _CardsStateBase extends State<CardsScreen> {
  final ImagePicker _picker = ImagePicker();
  final _search = TextEditingController();
  List<FedeltaCard> _cards = [];
  bool _loading = true;
  bool get _documents => widget.documents;
  bool get _isSearching => _documents && _search.text.trim().isNotEmpty;
  List<FedeltaCard> get _visibleCards => _isSearching
      ? _cards.where((card) => card.matchesDocumentQuery(_search.text)).toList()
      : _cards;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }
  String get _itemLabel => _documents ? 'documento' : 'card';
  bool _isPdf(String? path) => CardFileActions.isPdf(path);

  @override
  void initState() {
    super.initState();
    _loadCards();
  }

  Future<void> _loadCards() async {
    final list = await DatabaseHelper.instance.getAllCards(documents: _documents);
    if (!mounted) return;
    setState(() {
      _cards = list;
      _loading = false;
    });
  }

  Future<void> _onReorderCards(int oldIndex, int newIndex) async {
    if (_isSearching || oldIndex == newIndex) return;

    final updated = List<FedeltaCard>.from(_cards);
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex, moved);

    setState(() {
      _cards = updated;
    });

    await DatabaseHelper.instance.updateCardsOrder(updated, documents: _documents);
  }

  Future<void> _fileAction(FedeltaCard card, {required bool share}) async {
    final files = card.attachments;
    if (files.isEmpty) return;
    String? selected = files.first;
    if (files.length > 1) {
      selected = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(
        title: Text(share ? 'Quale allegato condividere?' : 'Quale allegato scaricare?'),
        content: SizedBox(width: 320, height: 320, child: ListView(children: [
          for (var i = 0; i < files.length; i++)
            ListTile(
              leading: Icon(_isPdf(files[i]) ? Icons.picture_as_pdf_outlined : Icons.image_outlined),
              title: Text('File ${i + 1}'),
              subtitle: files[i] == card.imagePath ? const Text('Anteprima') : null,
              onTap: () => Navigator.pop(ctx, files[i]),
            ),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annulla'))],
      ));
    }
    if (selected == null || !mounted) return;
    try {
      final file = await _risolviFileImmagine(selected);
      if (!mounted) return;
      await CardFileActions.run(context, file: file, title: card.nome, share: share);
    } catch (_) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossibile accedere al file.')));
    }
  }

  Future<void> _confermaEliminaCard(FedeltaCard card);

  Future<void> _aggiungiCartaDialog();

  Future<void> _modificaCartaDialog(FedeltaCard card);

  Future<File?> _risolviFileImmagine(String rawPath);

  Future<void> _cambiaImmagineCarta(FedeltaCard card, ImageSource source);

  Future<void> _ritagliaCardEsistente(FedeltaCard card);

  void _mostraOpzioniImmagine(FedeltaCard card);

  Widget _buildFullResImage(String path, {BoxFit fit = BoxFit.contain, double? width, double? height});

  Widget _buildCardPreview(FedeltaCard card);

  Future<void> _visualizzaCartaNitida(FedeltaCard card);
}

class _CardsScreenState extends _CardsStateBase
    with _CardEditDialogs,
        _CardImageActions,
        _CardImageWidgets,
        _CardLayout {}
