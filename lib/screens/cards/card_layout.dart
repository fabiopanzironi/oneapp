part of 'cards_screen.dart';

mixin _CardLayout on _CardsStateBase {
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Colors.white,
    appBar: const OneAppTopHeader(),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _aggiungiCartaDialog,
      icon: const Icon(Icons.add),
      label: Text(_documents ? 'Nuovo Documento' : 'Nuova Card'),
    ),
    body: Column(
      children: [
        if (_documents) _documentSearch(),
        Expanded(child: _cardList()),
      ],
    ),
  );

  Widget _documentSearch() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
    child: TextField(
      controller: _search,
      textInputAction: TextInputAction.search,
      onChanged: (_) => setState(() {}),
      onTapOutside: (_) => FocusScope.of(context).unfocus(),
      decoration: InputDecoration(
        hintText: 'Cerca per descrizione o note',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _search.text.isEmpty ? null : IconButton(
          tooltip: 'Azzera ricerca',
          icon: const Icon(Icons.close),
          onPressed: () => setState(_search.clear),
        ),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        isDense: true,
      ),
    ),
  );

  Widget _cardList() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: kAppPrimary));
    }
    final cards = _visibleCards;
    if (cards.isEmpty) {
      return Center(child: Text(_isSearching
          ? 'Nessun documento corrispondente'
          : _documents ? 'Nessun documento salvato' : 'Nessuna carta salvata'));
    }
    const padding = EdgeInsets.fromLTRB(12, 12, 12, 90);
    // Filtrando non si può trascinare: gli indici non sono quelli dell'elenco completo.
    if (_isSearching) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: Text(
          cards.length == 1 ? '1 documento trovato' : '${cards.length} documenti trovati',
          style: const TextStyle(color: Colors.blueGrey),
        )),
        Expanded(child: ListView.builder(
          padding: padding,
          itemCount: cards.length,
          itemBuilder: (_, i) => _cardTile(cards[i]),
        )),
      ]);
    }
    return ReorderableListView.builder(
      padding: padding,
      itemCount: cards.length,
      buildDefaultDragHandles: false,
      onReorderItem: _onReorderCards,
      itemBuilder: (_, i) => ReorderableDelayedDragStartListener(
        key: ValueKey('card_${cards[i].id ?? i}'),
        index: i,
        child: _cardTile(cards[i]),
      ),
    );
  }

  Widget _cardTile(FedeltaCard card) => Card(
    color: Colors.white,
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      onTap: () => _modificaCartaDialog(card),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: _buildCardPreview(card),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      horizontalTitleGap: 10,
      minLeadingWidth: 42,
      title: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(card.nome, maxLines: 1, softWrap: false,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
      ),
      subtitle: _isSearching && card.codice.trim().isNotEmpty
          ? Text(card.codice, maxLines: 2, overflow: TextOverflow.ellipsis)
          : null,
      trailing: _cardMenu(card),
    ),
  );

  Widget _cardMenu(FedeltaCard card) => PopupMenuButton<String>(
    tooltip: 'Azioni',
    onSelected: (action) async {
      switch (action) {
        case 'share':
          await _fileAction(card, share: true);
          break;
        case 'download':
          await _fileAction(card, share: false);
          break;
        case 'crop':
          await _ritagliaCardEsistente(card);
          break;
        case 'delete':
          await _confermaEliminaCard(card);
          break;
      }
    },
    itemBuilder: (_) => [
      if (!kIsWeb && card.imagePath?.isNotEmpty == true) ...[
        _menuItem('share', Icons.share_outlined, 'Condividi'),
        _menuItem('download', Icons.download_outlined, 'Scarica'),
        if (!_isPdf(card.imagePath))
          _menuItem('crop', Icons.crop, 'Ritaglia anteprima'),
      ],
      _menuItem('delete', Icons.delete_outline, 'Elimina', color: kAppDanger),
    ],
  );

  PopupMenuItem<String> _menuItem(String value, IconData icon, String label, {Color? color}) =>
      PopupMenuItem(value: value, child: ListTile(
        leading: Icon(icon, color: color), title: Text(label),
      ));
}
