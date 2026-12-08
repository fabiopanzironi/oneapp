import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../models/scadenza.dart';

class FormScadenzaResult {
  final Scadenza scadenza;
  final bool elimina;

  FormScadenzaResult(this.scadenza, {this.elimina = false});
}

/// Modulo unico di inserimento e modifica condiviso tra Dashboard, Elenco e Calendario Outlook.
Future<FormScadenzaResult?> mostraFormScadenza(
  BuildContext context, {
  Scadenza? esistente,
  DateTime? dataIniziale,
  String? categoriaIniziale,
}) {
  return showDialog<FormScadenzaResult>(
    context: context,
    builder: (ctx) => _ScadenzaFormDialog(
      esistente: esistente,
      dataIniziale: dataIniziale,
      categoriaIniziale: categoriaIniziale,
    ),
  );
}

class _ScadenzaFormDialog extends StatefulWidget {
  final Scadenza? esistente;
  final DateTime? dataIniziale;
  final String? categoriaIniziale;

  const _ScadenzaFormDialog({
    this.esistente,
    this.dataIniziale,
    this.categoriaIniziale,
  });

  @override
  State<_ScadenzaFormDialog> createState() => _ScadenzaFormDialogState();
}

class _ScadenzaFormDialogState extends State<_ScadenzaFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titoloCtrl;
  late TextEditingController _importoCtrl;
  late TextEditingController _noteCtrl;
  late String _categoria;
  late String _direzione;
  late DateTime _dataScadenza;
  late String _ricorrenza;
  late int _giorniPreavviso;
  late bool _reminderGiornaliero;

  @override
  void initState() {
    super.initState();
    final e = widget.esistente;
    final catInit = e?.categoria ?? widget.categoriaIniziale ?? 'utenza';
    final catInfo = infoCategoria(catInit);

    _titoloCtrl = TextEditingController(text: e?.titolo ?? '');
    _importoCtrl = TextEditingController(text: e?.importo != null ? e!.importo!.toStringAsFixed(2) : '');
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _categoria = catInit;
    _direzione = e?.direzione ?? catInfo.direzioneDefault;
    _dataScadenza = e?.dataScadenza ?? widget.dataIniziale ?? DateTime.now();
    _ricorrenza = e?.ricorrenza ?? catInfo.ricorrenzaDefault;
    _giorniPreavviso = e?.giorniPreavviso ?? 7;
    _reminderGiornaliero = e?.reminderGiornaliero ?? true;
  }

  @override
  void dispose() {
    _titoloCtrl.dispose();
    _importoCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _scegliData() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dataScadenza,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );
    if (picked != null) {
      setState(() => _dataScadenza = picked);
    }
  }

  void _salva() {
    if (!_formKey.currentState!.validate()) return;
    final impParsed = double.tryParse(_importoCtrl.text.trim().replaceAll(',', '.'));
    final now = DateTime.now().toUtc();

    final risultato = widget.esistente != null
        ? widget.esistente!.copyWith(
            titolo: _titoloCtrl.text.trim(),
            categoria: _categoria,
            direzione: _direzione,
            importo: impParsed,
            clearImporto: impParsed == null,
            dataScadenza: _dataScadenza,
            ricorrenza: _ricorrenza,
            giorniPreavviso: _giorniPreavviso,
            reminderGiornaliero: _reminderGiornaliero,
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            updatedAt: now,
          )
        : Scadenza(
            id: const Uuid().v4(),
            titolo: _titoloCtrl.text.trim(),
            categoria: _categoria,
            direzione: _direzione,
            importo: impParsed,
            dataScadenza: _dataScadenza,
            ricorrenza: _ricorrenza,
            giorniPreavviso: _giorniPreavviso,
            reminderGiornaliero: _reminderGiornaliero,
            stato: 'aperta',
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            updatedAt: now,
          );

    Navigator.of(context).pop(FormScadenzaResult(risultato));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.edit_calendar, color: Colors.indigo),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.esistente == null ? 'Configurazione Rapida Scadenza' : 'Modifica Scadenza',
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _titoloCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Titolo *',
                    hintText: 'Es. Bolletta Luce, Bollo Auto, Retta Papà',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Inserisci un titolo' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: _categoria,
                  decoration: const InputDecoration(
                    labelText: 'Categoria',
                    border: OutlineInputBorder(),
                  ),
                  items: kCategorieScadenze
                      .map((c) => DropdownMenuItem(
                            value: c.codice,
                            child: Row(
                              children: [
                                Icon(c.icona, size: 18, color: c.colore),
                                const SizedBox(width: 8),
                                Text(c.etichetta),
                              ],
                            ),
                          ))
                      .toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    final info = infoCategoria(val);
                    setState(() {
                      _categoria = val;
                      if (widget.esistente == null) {
                        _direzione = info.direzioneDefault;
                        _ricorrenza = info.ricorrenzaDefault;
                      }
                    });
                  },
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'uscita', label: Text('Uscita (Da pagare)'), icon: Icon(Icons.arrow_upward)),
                    ButtonSegment(value: 'entrata', label: Text('Entrata (Da incassare)'), icon: Icon(Icons.arrow_downward)),
                  ],
                  selected: {_direzione},
                  onSelectionChanged: (s) => setState(() => _direzione = s.first),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _importoCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Importo (€)',
                          hintText: 'Opzionale',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12)),
                        onPressed: _scegliData,
                        icon: const Icon(Icons.calendar_today, size: 18),
                        label: Text(
                          '${_dataScadenza.day.toString().padLeft(2, '0')}/${_dataScadenza.month.toString().padLeft(2, '0')}/${_dataScadenza.year}',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _ricorrenza,
                        decoration: const InputDecoration(labelText: 'Ricorrenza', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 'una_tantum', child: Text('Una tantum')),
                          DropdownMenuItem(value: 'mensile', child: Text('Mensile')),
                          DropdownMenuItem(value: 'bimestrale', child: Text('Bimestrale')),
                          DropdownMenuItem(value: 'trimestrale', child: Text('Trimestrale')),
                          DropdownMenuItem(value: 'semestrale', child: Text('Semestrale')),
                          DropdownMenuItem(value: 'annuale', child: Text('Annuale')),
                        ],
                        onChanged: (v) => setState(() => _ricorrenza = v ?? 'una_tantum'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _giorniPreavviso,
                        decoration: const InputDecoration(labelText: 'Preavviso', border: OutlineInputBorder()),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Il giorno stesso')),
                          DropdownMenuItem(value: 3, child: Text('3 giorni prima')),
                          DropdownMenuItem(value: 5, child: Text('5 giorni prima')),
                          DropdownMenuItem(value: 7, child: Text('7 giorni prima')),
                          DropdownMenuItem(value: 15, child: Text('15 giorni prima')),
                          DropdownMenuItem(value: 30, child: Text('30 giorni prima')),
                        ],
                        onChanged: (v) => setState(() => _giorniPreavviso = v ?? 7),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Reminder giornaliero fino a completamento'),
                  subtitle: const Text('Notifica ogni giorno alle 09:00 finché non premi Eseguito'),
                  value: _reminderGiornaliero,
                  onChanged: (v) => setState(() => _reminderGiornaliero = v),
                ),
                TextFormField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Note (IBAN, targa, riferimenti)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        if (widget.esistente != null)
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            onPressed: () => Navigator.of(context).pop(FormScadenzaResult(widget.esistente!, elimina: true)),
            icon: const Icon(Icons.delete_outline, size: 18),
            label: const Text('Elimina'),
          ),
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annulla')),
        FilledButton.icon(
          onPressed: _salva,
          icon: const Icon(Icons.check),
          label: const Text('Salva Scadenza'),
        ),
      ],
    );
  }
}
