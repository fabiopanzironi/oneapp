part of 'cards_screen.dart';

mixin _CardLayout on _CardsStateBase {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(),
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
                  onReorderItem: _onReorderCards,
                  itemBuilder: (ctx, i) {
                    final card = _cards[i];
                    return Card(
                      key: ValueKey('card_${card.id ?? i}'),
                      color: Colors.white,
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        onTap: () => _modificaCartaDialog(card),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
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
