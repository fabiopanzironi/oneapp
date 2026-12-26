import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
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

class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

abstract class _CardsStateBase extends State<CardsScreen> {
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
    if (oldIndex == newIndex) return;

    final updated = List<FedeltaCard>.from(_cards);
    final moved = updated.removeAt(oldIndex);
    updated.insert(newIndex, moved);

    setState(() {
      _cards = updated;
    });

    await DatabaseHelper.instance.updateCardsOrder(updated);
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
