import 'package:flutter/material.dart';
import '../models/scadenza.dart';

class FormScadenzaResult {
  final Scadenza scadenza;
  final bool elimina;

  FormScadenzaResult(this.scadenza, {this.elimina = false});
}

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
  static const List<String> _categorieDefault = [
    'Bollette',
    'Casa',
    'Abbonamenti',
    'Auto e Moto',
    'Salute',
    'Lavoro',
    'Fisco',
    'Altro',
  ];

  final _formKey = GlobalKey<FormState>();
  late TextEditingController _titoloCtrl;
  late TextEditingController _importoCtrl;
  late TextEditingController _noteCtrl;
  late String _categoria;
  late bool _isEntrata;
  late DateTime _dataScadenza;
  late String _periodicita;
  late int _giorniPreavviso;
  late bool _svegliaAttiva;

  @override
  void initState() {
    super.initState();
    final e = widget.esistente;
    final catInit = e?.categoria ?? widget.categoriaIniziale ?? 'Bollette';

    _titoloCtrl = TextEditingController(text: e?.titolo ?? '');
    _importoCtrl = TextEditingController(
      text: e?.importo != null ? e!.importo!.toStringAsFixed(2) : '',
    );
    _noteCtrl = TextEditingController(text: e?.note ?? '');
    _categoria = catInit.trim().isEmpty ? 'Bollette' : catInit.trim();
    _isEntrata = e?.isEntrata ?? false;
    _dataScadenza = e?.dataScadenza ?? widget.dataIniziale ?? DateTime.now();
    _periodicita = e?.periodicita ?? 'Una tantum';
    _giorniPreavviso = e?.giorniPreavviso ?? 1;
    _svegliaAttiva = e?.svegliaAttiva ?? true;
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
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _dataScadenza = picked);
    }
  }

  void _salva() {
    if (!_formKey.currentState!.validate()) return;
    final rawImporto = _importoCtrl.text.trim().replaceAll(',', '.');
    final parsedImporto = rawImporto.isEmpty ? null : double.tryParse(rawImporto);
    final e = widget.esistente;

    final risultato = e != null
        ? e.copyWith(
            titolo: _titoloCtrl.text.trim(),
            categoria: _categoria,
            importo: parsedImporto,
            clearImporto: parsedImporto == null,
            isEntrata: _isEntrata,
            dataScadenza: _dataScadenza,
            periodicita: _periodicita,
            minutiAnticipoSveglia: _giorniPreavviso * 1440,
            svegliaAnticipoAttiva: _giorniPreavviso > 0,
            svegliaAttiva: _svegliaAttiva,
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
            clearNote: _noteCtrl.text.trim().isEmpty,
          )
        : Scadenza(
            titolo: _titoloCtrl.text.trim(),
            categoria: _categoria,
            importo: parsedImporto,
            isEntrata: _isEntrata,
            periodicita: _periodicita,
            dataScadenza: _dataScadenza,
            svegliaAnticipoAttiva: _giorniPreavviso > 0,
            minutiAnticipoSveglia: _giorniPreavviso * 1440,
            svegliaAttiva: _svegliaAttiva,
            oraSveglia: '09:00',
            eseguita: false,
            attiva: true,
            note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
          );

    Navigator.of(context).pop(FormScadenzaResult(risultato));
  }

  @override
  Widget build(BuildContext context) {
    final dataLabel =
        '${_dataScadenza.day.toString().padLeft(2, '0')}/${_dataScadenza.month.toString().padLeft(2, '0')}/${_dataScadenza.year}';
    final catItems = {
      ..._categorieDefault,
      _categoria,
    }.toList();

    return AlertDialog(
      title: Text(widget.esistente == null ? 'Nuova Scadenza' : 'Modifica Scadenza'),
      content: SizedBox(
        width: 420,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _titoloCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Titolo *',
                    border: OutlineInputBorder(),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Inserisci un titolo' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _categoria,
                  decoration: const InputDecoration(
                    labelText: 'Categoria',
                    border: OutlineInputBorder(),
                  ),
                  items: catItems
                      .map((c) => DropdownMenuItem<String>(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) {
                      setState(() => _categoria = val);
                    }
                  },
                ),
                const SizedBox(height: 12),
                SegmentedButton<bool>(
                  segments: const [
                    ButtonSegment<bool>(value: false, label: Text('Uscita')),
                    ButtonSegment<bool>(value: true, label: Text('Entrata')),
                  ],
                  selected: {_isEntrata},
                  onSelectionChanged: (s) => setState(() => _isEntrata = s.first),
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
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: _scegliData,
                      icon: const Icon(Icons.calendar_today, size: 16),
                      label: Text(dataLabel),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _periodicita,
                        decoration: const InputDecoration(
                          labelText: 'Periodicità',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'Una tantum', child: Text('Una tantum')),
                          DropdownMenuItem(value: 'Mensile', child: Text('Mensile')),
                          DropdownMenuItem(value: 'Bimestrale', child: Text('Bimestrale')),
                          DropdownMenuItem(value: 'Trimestrale', child: Text('Trimestrale')),
                          DropdownMenuItem(value: 'Semestrale', child: Text('Semestrale')),
                          DropdownMenuItem(value: 'Annuale', child: Text('Annuale')),
                        ],
                        onChanged: (v) => setState(() => _periodicita = v ?? 'Una tantum'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        initialValue: _giorniPreavviso,
                        decoration: const InputDecoration(
                          labelText: 'Preavviso',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(value: 0, child: Text('Il giorno stesso')),
                          DropdownMenuItem(value: 1, child: Text('1 giorno prima')),
                          DropdownMenuItem(value: 3, child: Text('3 giorni prima')),
                          DropdownMenuItem(value: 5, child: Text('5 giorni prima')),
                          DropdownMenuItem(value: 7, child: Text('7 giorni prima')),
                          DropdownMenuItem(value: 15, child: Text('15 giorni prima')),
                        ],
                        onChanged: (v) => setState(() => _giorniPreavviso = v ?? 1),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Sveglia attiva'),
                  value: _svegliaAttiva,
                  onChanged: (v) => setState(() => _svegliaAttiva = v),
                ),
                TextFormField(
                  controller: _noteCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Note',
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
            onPressed: () => Navigator.of(context)
                .pop(FormScadenzaResult(widget.esistente!, elimina: true)),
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
