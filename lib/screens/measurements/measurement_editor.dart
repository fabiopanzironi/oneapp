import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../app/app_colors.dart';
import '../../models/measurement.dart';
import '../../services/attachments/allegato_attivita_helper.dart';
import '../../services/database/measurement_repository.dart';
import '../../widgets/attivita/activity_notes_field.dart';
import '../../widgets/attivita/attivita_attachments_section.dart';
import '../../widgets/attivita/offline_voice_dialog.dart';
import '../../widgets/common/compact_confirmation.dart';
import '../../widgets/common/oneapp_top_header.dart';

class MeasurementEditor extends StatefulWidget {
  final Measurement? existing;
  final MeasurementKind initialKind;
  final Measurement? initialSeries;
  const MeasurementEditor({super.key, this.existing, this.initialKind = MeasurementKind.weight, this.initialSeries});

  @override
  State<MeasurementEditor> createState() => _MeasurementEditorState();
}

class _MeasurementEditorState extends State<MeasurementEditor> {
  final _form = GlobalKey<FormState>();
  final _value = TextEditingController(), _second = TextEditingController();
  final _name = TextEditingController(), _unit = TextEditingController();
  final _notes = TextEditingController();
  late MeasurementKind _kind;
  late DateTime _date;
  late List<String> _attachments;
  bool _busy = false, _attachmentsOpen = true;

  @override
  void initState() {
    super.initState();
    final item = widget.existing;
    _kind = item?.kind ?? widget.initialKind;
    _date = item?.recordedAt ?? DateTime.now();
    _attachments = [...?item?.attachments];
    if (item != null) {
      _value.text = Measurement.formatNumber(item.value);
      _second.text = item.secondValue == null ? '' : Measurement.formatNumber(item.secondValue!);
      _name.text = item.name;
      _unit.text = item.unit;
      _notes.text = item.notes;
    } else if (widget.initialSeries != null) {
      _name.text = widget.initialSeries!.name;
      _unit.text = widget.initialSeries!.unit;
    }
  }

  @override
  void dispose() {
    for (final c in [_value, _second, _name, _unit, _notes]) { c.dispose(); }
    super.dispose();
  }

  void _error(String message) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pickDate() async {
    if (_busy) return;
    final now = DateTime.now();
    final chosen = await showDatePicker(context: context, initialDate: _date,
      firstDate: DateTime(1900), lastDate: DateTime(now.year + 1));
    if (chosen != null && mounted) {
      setState(() => _date = DateTime(chosen.year, chosen.month, chosen.day, _date.hour, _date.minute));
    }
  }

  Future<void> _pickTime() async {
    if (_busy) return;
    final chosen = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (chosen != null && mounted) {
      setState(() => _date = DateTime(_date.year, _date.month, _date.day, chosen.hour, chosen.minute));
    }
  }

  Future<void> _dictate() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      final text = await recordOfflineNotes(context);
      if (!mounted || text == null || text.trim().isEmpty) return;
      final previous = _notes.text.trimRight();
      _notes.text = previous.isEmpty ? text.trim() : '$previous\n${text.trim()}';
      _notes.selection = TextSelection.collapsed(offset: _notes.text.length);
    } catch (_) {
      _error('Dettatura delle note non riuscita.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _chooseAttachment(int? index) async {
    if (_busy || (index == null && _attachments.length >= 3)) return;
    setState(() => _busy = true);
    try {
      final path = await AllegatoAttivitaHelper.scegliESalvaAllegato(context: context);
      if (!mounted || path == null) return;
      setState(() {
        if (index == null) { _attachments.add(path); }
        else { _attachments[index] = path; }
      });
    } catch (_) {
      _error('Impossibile aggiungere l’allegato.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await MeasurementRepository.instance.save(Measurement(
        id: widget.existing?.id, kind: _kind,
        name: _kind.named ? _name.text.trim() : _kind.label,
        unit: _kind == MeasurementKind.custom ? _unit.text.trim() : _kind.unit,
        value: Measurement.parseValue(_value.text, positive: _kind != MeasurementKind.custom)!,
        secondValue: _kind.dual ? Measurement.parseValue(_second.text) : null,
        recordedAt: _date, notes: _notes.text.trim(), attachments: List.of(_attachments),
      ));
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      _error('Salvataggio non riuscito. Riprova.');
    } finally { if (mounted) setState(() => _busy = false); }
  }

  Widget _textField(TextEditingController controller, String label, {String? hint}) => TextFormField(
    controller: controller, enabled: !_busy,
    decoration: InputDecoration(labelText: label, hintText: hint, border: const OutlineInputBorder()),
    validator: (v) => v == null || v.trim().isEmpty ? 'Campo obbligatorio' : null,
  );

  Widget _number(TextEditingController controller, String label) => TextFormField(
    controller: controller, enabled: !_busy,
    keyboardType: TextInputType.numberWithOptions(decimal: true, signed: _kind == MeasurementKind.custom),
    decoration: InputDecoration(labelText: label, suffixText: _kind == MeasurementKind.custom ? null : _kind.unit,
      border: const OutlineInputBorder()),
    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, color: kAppPrimary),
    validator: (v) => Measurement.parseValue(v ?? '', positive: _kind != MeasurementKind.custom) == null ? 'Valore non valido' : null,
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: OneAppTopHeader(showSettings: !_busy),
    body: PopScope(
      canPop: !_busy,
      child: CompactConfirmation(
        onConfirm: _busy ? null : _save,
        child: Form(key: _form, child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.existing == null ? 'Nuova misurazione' : 'Modifica misurazione',
              style: const TextStyle(fontSize: 24, color: kAppPrimary, fontWeight: FontWeight.w700)),
            const SizedBox(height: 20),
            DropdownButtonFormField<MeasurementKind>(
              value: _kind, isExpanded: true,
              decoration: const InputDecoration(labelText: 'Tipologia', border: OutlineInputBorder()),
              items: [for (final k in MeasurementKind.values) DropdownMenuItem(value: k, child: Text(k.label))],
              onChanged: _busy ? null : (next) {
                if (next == null || next == _kind) return;
                setState(() { _kind = next; _name.clear(); _unit.clear(); _value.clear(); _second.clear(); });
              },
            ),
            const SizedBox(height: 16),
            if (_kind.named) ...[
              _textField(_name, 'Nome della misurazione', hint: _kind == MeasurementKind.body ? 'Es. Circonferenza vita' : 'Es. Distanza'),
              const SizedBox(height: 12),
            ],
            if (_kind == MeasurementKind.custom) ...[
              _textField(_unit, 'Unità di misura', hint: 'Es. km'),
              const SizedBox(height: 12),
            ],
            _number(_value, _kind.dual ? 'Sistolica' : _kind == MeasurementKind.weight ? 'Peso' : 'Valore'),
            if (_kind.dual) ...[const SizedBox(height: 12), _number(_second, 'Diastolica')],
            const SizedBox(height: 16),
            Row(children: [
              Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : _pickDate, icon: const Icon(Icons.calendar_today_outlined),
                label: Text(DateFormat('dd/MM/yyyy').format(_date)))),
              const SizedBox(width: 8),
              Expanded(child: OutlinedButton.icon(onPressed: _busy ? null : _pickTime, icon: const Icon(Icons.access_time),
                label: Text(DateFormat('HH:mm').format(_date)))),
            ]),
            const SizedBox(height: 18),
            const Text('Note (facoltative)', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 8),
            ActivityNotesField(controller: _notes, enabled: !_busy,
              showMicrophone: !kIsWeb && defaultTargetPlatform == TargetPlatform.android,
              onMicrophone: _busy ? null : _dictate),
            const SizedBox(height: 12),
            AttivitaAttachmentsSection(
              paths: _attachments, isOpen: _attachmentsOpen, editing: true,
              onToggle: () => setState(() => _attachmentsOpen = !_attachmentsOpen),
              onChoose: _chooseAttachment,
              onRemove: (i) { if (!_busy) setState(() => _attachments.removeAt(i)); },
              onOpen: (path, _) { if (!_busy) AllegatoAttivitaHelper.apriAllegatoConProgramma(context, path); },
            ),
          ],
        )),
      ),
    ),
  );
}
