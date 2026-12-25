part of 'nuova_scadenza_screen.dart';

mixin _NewActivityLayout on _NewActivityStateBase {
  @override
  Widget build(BuildContext context) {
    final isRicorrente = _periodicita != 'Una tantum';
    final totOccorrenzeCalcolate = _calcolaNumeroOccorrenze();

    final catItems = <String>{
      ..._categorie,
      if (_categoria != null && _categoria!.trim().isNotEmpty)
        _categoria!.trim(),
    }.toList();

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: const OneAppTopHeader(),
      body: !_advanceLoaded ? const Center(child: CircularProgressIndicator()) : Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            ...buildAttivitaBasicFields(
              context: context,
              imagePath: _imagePath,
              onImageTap: _mostraOpzioniImmagine,
              titleController: _titoloCtrl,
              showVoiceInput:
                  !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
              onVoiceInput: _savingActivity || _voiceBusy
                  ? null
                  : _dettaAttivita,
              dueDate: _dataScadenza,
              onDateChanged: (date) => setState(() => _dataScadenza = date),
              dueTime: _oraSveglia,
              onTimeChanged: (v) => setState(() => _oraSveglia = v),
              catItems: catItems,
              category: _categoria,
              onAddCategory: _aggiungiCategoria,
              onManageCategories: _gestisciCategorie,
              onCategoryChanged: (v) async {
                if (v == null) return;
                final catIcon = await CategoryService.instance.getCategoryIcon(
                  v,
                );
                if (!mounted) return;
                setState(() {
                  _categoria = v;
                  _categoriaSceltaUtente = true;
                  if (!_iconaPersonalizzataUtente &&
                      catIcon != null &&
                      catIcon.trim().isNotEmpty) {
                    _imagePath = catIcon.trim();
                  }
                });
              },
            ),
            AttivitaAlarmSection(
              isOpen: _ripetizioneAperta,
              onToggle: () =>
                  setState(() => _ripetizioneAperta = !_ripetizioneAperta),
              periodicity: _periodicita,
              onPeriodicityChanged: (v) => setState(() => _periodicita = v),
              advanceEnabled: _svegliaAnticipoAttiva,
              onAdvanceChanged: (v) =>
                  setState(() => _svegliaAnticipoAttiva = v),
              advanceMinutes: _minutiAnticipoSveglia,
              onAdvanceMinutesChanged: (v) =>
                  setState(() => _minutiAnticipoSveglia = v),
              alarmEnabled: _svegliaAttiva,
              onAlarmChanged: (v) => setState(() => _svegliaAttiva = v),
              extraOptions: [
                if (isRicorrente) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: kAppAccentSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Occorrenze ($totOccorrenzeCalcolate):'),
                        DropdownButton<String>(
                          value: _selectedOccorrenzaId,
                          items: _occorrenzaOptions
                              .map(
                                (o) => DropdownMenuItem(
                                  value: o.id,
                                  child: Text(o.label),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null)
                              setState(() => _selectedOccorrenzaId = v);
                          },
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 10),
              ],
            ),
            ...buildAttivitaExtraFields(
              amountOpen: _importoAperto,
              onAmountToggle: () =>
                  setState(() => _importoAperto = !_importoAperto),
              amountController: _importoCtrl,
              amountLabel: 'Importo (€) - opzionale',
              isIncome: _isEntrata,
              onIncomeChanged: (v) => setState(() => _isEntrata = v),
              notesOpen: _noteAperte,
              onNotesToggle: () => setState(() => _noteAperte = !_noteAperte),
              notesController: _noteCtrl,
              showNotesMicrophone: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
              onNotesMicrophone: _savingActivity || _voiceBusy ? null : _dettaNote,
            ),
            AttivitaAttachmentsSection(
              paths: _allegatiPaths,
              isOpen: _allegatiAperti,
              onToggle: () =>
                  setState(() => _allegatiAperti = !_allegatiAperti),
              onChoose: (index) => _scegliAllegato(replaceIndex: index),
              onRemove: (index) =>
                  setState(() => _allegatiPaths.removeAt(index)),
            ),
            AttivitaMapsSection(
              controller: _mapsCtrl,
              isOpen: _mapsOpen,
              onToggle: () => setState(() => _mapsOpen = !_mapsOpen),
            ),
            const SizedBox(height: 10),
            SafeArea(
              top: false,
              child: SizedBox(
                height: 52,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF1565C0),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(26),
                    ),
                  ),
                  onPressed: _savingActivity || _voiceBusy ? null : _salva,
                  icon: const Icon(Icons.check),
                  label: const Text(
                    'Salva scadenza',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
