part of 'modifica_scadenza_screen.dart';

mixin _EditActivityLayout on _EditActivityStateBase {
  @override
  Widget build(BuildContext context) {

    final catItems = <String>{
      ..._categorie,
      if (_categoria.trim().isNotEmpty) _categoria.trim(),
    }.toList();

    final extraFields = buildAttivitaExtraFields(
      amountOpen: _importoAperto,
      onAmountToggle: () => setState(() => _importoAperto = !_importoAperto),
      amountController: _importoCtrl,
      amountLabel: 'Importo (€) - lascia vuoto se non noto',
      isIncome: _isEntrata,
      onIncomeChanged: (v) => setState(() => _isEntrata = v),
      notesOpen: _noteAperte,
      onNotesToggle: () => setState(() => _noteAperte = !_noteAperte),
      notesController: _noteCtrl,
      showNotesMicrophone: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
      onNotesMicrophone: _savingActivity || _voiceBusy ? null : _dettaNote,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        actions: [
          if (widget.scadenza.id != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              tooltip: 'Azioni attività',
              onSelected: (value) async {
                if (value == 'eseguita') {
                  await _toggleEseguitaERientra();
                } else if (value == 'elimina') {
                  await _elimina();
                } else if (value == 'copia') {
                  await _copiaAttivita();
                }
              },
              itemBuilder: (ctx) => [
                PopupMenuItem<String>(
                  value: 'eseguita',
                  child: Row(
                    children: [
                      Icon(
                        _eseguita ? Icons.undo_rounded : Icons.check_circle_outline,
                        color: const Color(0xFF2E7D32),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _eseguita ? 'Segna da eseguire' : 'Eseguita',
                        style: const TextStyle(color: Color(0xFF1B5E20)),
                      ),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'copia',
                  child: Row(
                    children: [
                      Icon(Icons.copy_rounded, color: Color(0xFF1565C0), size: 20),
                      SizedBox(width: 10),
                      Text('Copia'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'elimina',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline, color: kAppDanger, size: 20),
                      SizedBox(width: 10),
                      Text('Elimina', style: TextStyle(color: kAppDanger)),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
      body: CompactConfirmation(onConfirm: _savingActivity || _voiceBusy ? null : _salva, child: Form(
        key: _formKey,
        child: ActivityReorderableForm(
          enabled: !_savingActivity && !_voiceBusy,
          header: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              buildAttivitaImageField(
                imagePath: _imagePath,
                onImageTap: _mostraOpzioniImmagine,
              ),
              ...buildAttivitaFixedFields(
                context: context,
                titleController: _titoloCtrl,
                dueDate: _dataScadenza,
                onDateChanged: (date) => setState(() => _dataScadenza = date),
                dueTime: _oraSveglia,
                onTimeChanged: (v) => setState(() => _oraSveglia = v),
              ),
              ...buildAttivitaCategoryFields(
                catItems: catItems,
                category: _categoria,
                onAddCategory: _aggiungiCategoria,
                onManageCategories: _gestisciCategorie,
                onCategoryChanged: (v) async {
                  if (v == null) return;
                  final catIcon = await CategoryService.instance.getCategoryIcon(v);
                  if (!mounted) return;
                  setState(() {
                    _categoria = v;
                    if (!_iconaPersonalizzataUtente &&
                        catIcon != null && catIcon.trim().isNotEmpty) {
                      _imagePath = catIcon.trim();
                    }
                  });
                },
              ),
              ActivityReference(controller: _referenceCtrl),
            ],
          ),
          fields: {
            ActivityFormField.notifications: AttivitaAlarmSection(
              isOpen: _ripetizioneAperta,
              onToggle: () => setState(() => _ripetizioneAperta = !_ripetizioneAperta),
              periodicity: _periodicita,
              onPeriodicityChanged: (v) => setState(() => _periodicita = v),
              advanceEnabled: _svegliaAnticipoAttiva,
              onAdvanceChanged: (v) => setState(() { _svegliaAnticipoAttiva = v; _advanceChanged = true; }),
              advanceMinutes: _minutiAnticipoSveglia,
              onAdvanceMinutesChanged: (v) => setState(() { _minutiAnticipoSveglia = v; _advanceChanged = true; }),
              alarmEnabled: _svegliaAttiva,
              onAlarmChanged: (v) => setState(() => _svegliaAttiva = v),
              extraOptions: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Segnata come eseguita'),
                    activeThumbColor: kAppPrimary,
                    value: _eseguita,
                    onChanged: (v) => setState(() => _eseguita = v),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Scadenza attiva'),
                    activeThumbColor: kAppPrimary,
                    value: _attiva,
                    onChanged: (v) => setState(() => _attiva = v),
                  ),
              ],
            ),
            ActivityFormField.amount: Column(crossAxisAlignment:CrossAxisAlignment.stretch, children:[
              extraFields[0],
              ValueListenableBuilder<TextEditingValue>(valueListenable:_importoCtrl,builder:(context,value,_) {
                final amount = parseAttivitaImporto(value.text);
                if (amount == null || !amount.isFinite || amount < 0) return const SizedBox.shrink();
                return Padding(padding:const EdgeInsets.only(bottom:10),child:OutlinedButton.icon(
                  onPressed:_savingActivity || _voiceBusy ? null : _registerPayment,
                  icon:const Icon(Icons.receipt_long_outlined),
                  label:Text(_paidDate == null ? 'Registra pagamento' : 'Pagamento: € ${_paidAmount?.toStringAsFixed(2) ?? ""} · ${DateFormat("dd/MM/yyyy").format(_paidDate!)}'),
                ));
              }),
              if (_paidDate != null) TextButton(onPressed: _savingActivity || _voiceBusy ? null : () => setState(() {_paidAmount=null;_paidDate=null;}),
                child:const Text('Rimuovi registrazione pagamento')),
            ]),
            ActivityFormField.notes: extraFields[1],
            ActivityFormField.attachments: AttivitaAttachmentsSection(
              paths: _allegatiPaths,
              isOpen: _allegatiAperti,
              onToggle: () => setState(() => _allegatiAperti = !_allegatiAperti),
              onChoose: (index) => _scegliAllegato(replaceIndex: index),
              onRemove: (index) => setState(() => _allegatiPaths.removeAt(index)),
              editing: true,
              existsOnDisk: _allegatiEsistentiSuDisco,
              onOpen: _apriOCondividiAllegato,
            ),
            ActivityFormField.maps: AttivitaMapsSection(
              controller: _mapsCtrl,
              isOpen: _mapsOpen,
              onToggle: () => setState(() => _mapsOpen = !_mapsOpen),
            ),
          },
          footer: const SizedBox.shrink(),
        ),
      )),
    );
  }
}
