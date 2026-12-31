import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../app/app_colors.dart';
import '../../models/tasklist.dart';
import '../../services/database/tasklist_repository.dart';
import '../../services/settings/navigation_settings.dart';
import '../../widgets/attivita/tasklist_voice_dialog.dart';
import '../../widgets/attivita/attivita_image_picker.dart';
import '../../widgets/common/oneapp_top_header.dart';
import '../../widgets/common/compact_confirmation.dart';
import 'tasklist_appearance.dart';

class TasklistScreen extends StatefulWidget {
  const TasklistScreen({super.key});
  @override
  State<TasklistScreen> createState() => _TasklistScreenState();
}

class _TasklistScreenState extends State<TasklistScreen> {
  final _repo = TasklistRepository.instance;
  final _searchCtrl = TextEditingController();
  List<AinappTasklist> _lists = [];
  bool _searchOpen = false;
  int _filter = 1; // 0 all, 1 active, 2 complete, 3 trash
  bool _loading = true, _writing = false, _scrolling = false;
  Timer? _toastTimer;
  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    try {
      final lists = await _repo.all();
      if (mounted)
        setState(() {
          _lists = lists;
          _loading = false;
        });
    } catch (_) {
      if (mounted) {
        setState(() => _loading = false);
        _toast('Caricamento non riuscito.');
      }
    }
  }

  void _toast(String message, {VoidCallback? restore}) {
    if (!mounted) return;
    _toastTimer?.cancel();
    final messenger = ScaffoldMessenger.of(context);
    messenger.hideCurrentSnackBar();
    final controller = messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 3),
        action: restore == null
            ? null
            : SnackBarAction(label: 'Ripristina', onPressed: restore),
      ),
    );
    _toastTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) controller.close();
    });
  }

  Future<void> _restore(int id) async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      await _repo.restore(id);
      if (!mounted) return;
      setState(() {
        _filter = 1;
        _searchCtrl.clear();
      });
      await _reload();
      _toast('Tasklist ripristinata.');
    } catch (_) {
      _toast('Ripristino non riuscito.');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _trash(AinappTasklist list) async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      await _repo.trash(list.id!);
      await _reload();
      _toast(
        'Tasklist spostata nel cestino.',
        restore: () => _restore(list.id!),
      );
    } catch (_) {
      _toast('Eliminazione non riuscita.');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _complete(AinappTasklist list) async {
    if (_writing) return;
    setState(() => _writing = true);
    try {
      await _repo.save(
        list.copyWith(
          items: list.items
              .map((item) => TaskItem(item.text, done: !list.completed))
              .toList(),
          completed: !list.completed,
        ),
      );
      await _reload();
    } catch (_) {
      _toast('Salvataggio non riuscito.');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _edit([AinappTasklist? list]) async {
    if (_writing) return;
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _TasklistEditor(existing: list)),
    );
    if (result == true && mounted) await _reload();
  }

  Future<void> _clear(AinappTasklist list) async {
    if (_writing || list.items.isEmpty || list.id == null) return;
    final confirmed = await _confirmClearTasklist(
      context,
      list.title,
      list.items.length,
    );
    if (!mounted || !confirmed || _writing) return;
    setState(() => _writing = true);
    try {
      await _repo.clearItems(list.id!);
      if (mounted)
        setState(() {
          _filter = 1;
          _searchCtrl.clear();
        });
      await _reload();
      _toast('Tasklist svuotata. Pronta per essere riutilizzata.');
    } catch (_) {
      _toast('Svuotamento non riuscito.');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _actions(AinappTasklist list) async {
    if (_writing) return;
    final action = await showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              title: Text(
                list.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            if (list.deletedAt != null)
              ListTile(
                leading: const Icon(Icons.restore),
                title: const Text('Ripristina'),
                onTap: () => Navigator.pop(ctx, 'restore'),
              )
            else ...[
              ListTile(
                leading: const Icon(Icons.edit, color: kAppPrimary),
                title: const Text('Modifica'),
                onTap: () => Navigator.pop(ctx, 'edit'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.check_circle_outline,
                  color: kAppPrimary,
                ),
                title: Text(
                  list.completed ? 'Segna da eseguire' : 'Segna come eseguita',
                ),
                onTap: () => Navigator.pop(ctx, 'done'),
              ),
              ListTile(
                leading: const Icon(
                  Icons.delete_sweep_outlined,
                  color: kAppDanger,
                ),
                title: const Text('Svuota'),
                enabled: list.items.isNotEmpty,
                onTap: () => Navigator.pop(ctx, 'clear'),
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline, color: kAppDanger),
                title: const Text(
                  'Elimina',
                  style: TextStyle(color: kAppDanger),
                ),
                onTap: () => Navigator.pop(ctx, 'trash'),
              ),
            ],
          ],
        ),
      ),
    );
    if (!mounted) return;
    switch (action) {
      case 'restore':
        await _restore(list.id!);
        break;
      case 'edit':
        await _edit(list);
        break;
      case 'done':
        await _complete(list);
        break;
      case 'trash':
        await _trash(list);
        break;
      case 'clear':
        await _clear(list);
        break;
      default:
        break;
    }
  }

  Future<void> _reorderLists(
    List<AinappTasklist> visible,
    int oldIndex,
    int newIndex,
  ) async {
    if (_writing || _filter == 3) return;
    if (newIndex > oldIndex) newIndex--;
    if (newIndex == oldIndex) return;
    final ordered = [...visible];
    ordered.insert(newIndex, ordered.removeAt(oldIndex));
    final ids = ordered.map((l) => l.id!).toList();
    final selected = ids.toSet();
    var i = 0;
    setState(() {
      _writing = true;
      _lists = _lists
          .map((l) => selected.contains(l.id) ? ordered[i++] : l)
          .toList();
    });
    try {
      await _repo.reorder(ids);
      await _reload();
    } catch (_) {
      await _reload();
      _toast('Riordino non riuscito.');
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Widget _filterChip(int i, String label) => Expanded(
    child: Padding(
      padding: EdgeInsets.only(right: i == 3 ? 0 : 4),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: () => setState(() => _filter = i),
        child: Container(
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: i == _filter ? const Color(0xFF37474F) : Colors.white,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: i == _filter
                  ? const Color(0xFF37474F)
                  : Colors.grey.shade300,
            ),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                color: i == _filter ? Colors.white : Colors.black87,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) {
    final query = _searchCtrl.text.trim().toLowerCase();
    final active = _lists
        .where((l) => l.deletedAt == null && !l.completed)
        .length;
    final completed = _lists
        .where((l) => l.deletedAt == null && l.completed)
        .length;
    final filtered = _lists
        .where(
          (l) =>
              (_filter == 3
                  ? l.deletedAt != null
                  : l.deletedAt == null &&
                        (_filter == 0 ||
                            (_filter == 1 ? !l.completed : l.completed))) &&
              (l.title.toLowerCase().contains(query) ||
                  l.items.any((i) => i.text.toLowerCase().contains(query))),
        )
        .toList();
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        actions: [
          IconButton(
            tooltip: 'Cerca tasklist',
            icon: Icon(_searchOpen ? Icons.search_off : Icons.search),
            onPressed: () => setState(() {
              _searchOpen = !_searchOpen;
              if (!_searchOpen) _searchCtrl.clear();
            }),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _reload,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.depth == 0 &&
                      n is ScrollStartNotification &&
                      !_scrolling)
                    setState(() => _scrolling = true);
                  if (n.depth == 0 && n is ScrollEndNotification && _scrolling)
                    setState(() => _scrolling = false);
                  return false;
                },
                child: ReorderableListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                  physics: const AlwaysScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: filtered.length,
                  onReorder: (oldIndex, newIndex) =>
                      _reorderLists(filtered, oldIndex, newIndex),
                  proxyDecorator: (child, index, animation) => Material(
                    color: Colors.transparent,
                    elevation: 4,
                    borderRadius: BorderRadius.circular(18),
                    child: child,
                  ),
                  header: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        NavigationSettings.instance.config.value.labelFor(
                          AppSection.tasklist,
                        ),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 24,
                          color: kAppPrimary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (_searchOpen) ...[
                        TextField(
                          controller: _searchCtrl,
                          autofocus: true,
                          onChanged: (_) => setState(() {}),
                          decoration: const InputDecoration(
                            prefixIcon: Icon(Icons.search),
                            hintText: 'Cerca tasklist o voce',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: kAppAccentSoft,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Da eseguire',
                              style: TextStyle(
                                color: kAppPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '$active',
                                    style: const TextStyle(
                                      color: kAppPrimary,
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                Text(
                                  'Eseguite: $completed',
                                  style: const TextStyle(
                                    color: kAppPrimary,
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          _filterChip(0, 'Tutte'),
                          _filterChip(1, 'Da fare'),
                          _filterChip(2, 'Eseguite'),
                          _filterChip(3, 'Cestino'),
                        ],
                      ),
                      const SizedBox(height: 14),
                      if (filtered.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: Text('Nessuna tasklist')),
                        ),
                    ],
                  ),
                  itemBuilder: (context, index) {
                    final list = filtered[index];
                    final card = CompactTasklistCard(
                      key: ValueKey('card-${list.id}'),
                      list: list,
                      onTap: list.deletedAt == null && !_writing
                          ? () => _edit(list)
                          : null,
                      onLongPress: list.deletedAt != null
                          ? () => _actions(list)
                          : null,
                      onActions: list.deletedAt == null && !_writing
                          ? () => _actions(list)
                          : null,
                      onRestore: list.deletedAt != null && !_writing
                          ? () => _restore(list.id!)
                          : null,
                    );
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey(list.id),
                      index: index,
                      enabled: !_writing && _filter != 3,
                      child: card,
                    );
                  },
                ),
              ),
            ),
      floatingActionButton: _filter == 3 || _scrolling
          ? null
          : FloatingActionButton.extended(
              onPressed: _writing ? null : () => _edit(),
              icon: const Icon(Icons.add),
              label: const Text(
                'Nuova Tasklist',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
    );
  }
}

Future<bool> _confirmClearTasklist(
  BuildContext context,
  String title,
  int count,
) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        icon: const Icon(
          Icons.delete_sweep_outlined,
          color: kAppDanger,
          size: 36,
        ),
        title: Text('Svuotare "$title"?'),
        content: Text(
          'Verranno rimosse tutte le $count voci. Il titolo, l’immagine, i colori e la tasklist rimarranno pronti per un nuovo utilizzo.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: kAppDanger),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Svuota'),
          ),
        ],
      ),
    ) ==
    true;

class _TasklistEditor extends StatefulWidget {
  const _TasklistEditor({this.existing});
  final AinappTasklist? existing;
  @override
  State<_TasklistEditor> createState() => _TasklistEditorState();
}

class _TasklistEditorState extends State<_TasklistEditor> {
  final _title = TextEditingController(), _new = TextEditingController();
  final _form = GlobalKey<FormState>();
  late AinappTasklist _draft;
  List<TaskItem> _items = [];
  bool _voiceBusy = false, _saving = false, _voiceReview = false;
  bool get _busy => _saving || _voiceBusy;
  @override
  void initState() {
    super.initState();
    _draft =
        widget.existing ??
        AinappTasklist(title: '', createdAt: DateTime.now(), items: []);
    _title.text = _draft.title;
    _items = [..._draft.items];
  }

  @override
  void dispose() {
    _title.dispose();
    _new.dispose();
    super.dispose();
  }

  void _add() {
    final text = _new.text.trim();
    if (text.isEmpty) return;
    setState(() => _items.add(TaskItem(text)));
    _new.clear();
  }

  void _image() => AttivitaImagePicker(
    imagePath: _draft.imagePath,
    maxImageSize: 800,
    onChanged: (value) {
      if (mounted)
        setState(
          () => _draft = _draft.copyWith(
            imagePath: value,
            clearImage: value == null,
          ),
        );
    },
  ).show(context);
  Future<void> _appearance() async {
    final result = await Navigator.of(context).push<AinappTasklist>(
      MaterialPageRoute(
        builder: (_) => TasklistAppearanceScreen(
          list: _draft.copyWith(
            title: _title.text.trim().isEmpty
                ? 'Nuova Tasklist'
                : _title.text.trim(),
          ),
        ),
      ),
    );
    if (result != null && mounted) setState(() => _draft = result);
  }

  Future<void> _voice() async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() => _voiceBusy = true);
    try {
      final draft = await recordGuidedTasklist(context);
      if (!mounted || draft == null) return;
      setState(() {
        if (draft.title.isNotEmpty) _title.text = draft.title;
        _items.addAll(draft.items.map((i) => TaskItem(i)));
        _voiceReview = draft.items.isNotEmpty;
      });
      if (draft.items.isEmpty && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Nessuna voce riconosciuta. Puoi riprovare o scriverla.',
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Riconoscimento offline non riuscito.')),
        );
    } finally {
      if (mounted) setState(() => _voiceBusy = false);
    }
  }

  Future<void> _save() async {
    if (_busy) return;
    _add();
    if (!_form.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      await TasklistRepository.instance.save(
        _draft.copyWith(
          title: _title.text.trim(),
          items: [..._items],
          completed: _items.isEmpty
              ? _draft.completed
              : _items.every((i) => i.done),
        ),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Salvataggio non riuscito. Riprova.')),
        );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _clearDraft() async {
    if (_busy || _items.isEmpty) return;
    if (!await _confirmClearTasklist(
          context,
          _title.text.trim(),
          _items.length,
        ) ||
        !mounted)
      return;
    setState(() {
      _items.clear();
      _new.clear();
      _draft = _draft.copyWith(completed: false);
      _voiceReview = false;
    });
  }

  void _reorderItems(int oldIndex, int newIndex) {
    if (_busy) return;
    if (newIndex > oldIndex) newIndex--;
    if (newIndex == oldIndex) return;
    setState(() => _items.insert(newIndex, _items.removeAt(oldIndex)));
  }

  Future<void> _editItem(int i) async {
    if (_busy) return;
    var proposed = _items[i].text;
    final value = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Modifica voce'),
        content: TextFormField(
          initialValue: proposed,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Descrizione',
            border: OutlineInputBorder(),
          ),
          onChanged: (v) => proposed = v,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, proposed.trim()),
            child: const Text('Conferma'),
          ),
        ],
      ),
    );
    if (mounted && value != null && value.isNotEmpty)
      setState(() => _items[i] = TaskItem(value, done: _items[i].done));
  }

  @override
  Widget build(BuildContext context) {
    final canVoice = !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: OneAppTopHeader(
        actions: [
          TextButton.icon(
            onPressed: _busy || _items.isEmpty ? null : _clearDraft,
            icon: const Icon(Icons.delete_sweep_outlined, color: kAppDanger),
            label: const Text('Svuota', style: TextStyle(color: kAppDanger)),
          ),
        ],
      ),
      body: CompactConfirmation(
        onConfirm: _busy ? null : _save,
        child: Form(
          key: _form,
          child: ReorderableListView.builder(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 16),
            buildDefaultDragHandles: false,
            itemCount: _items.length,
            onReorder: _reorderItems,
            header: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Column(
                    children: [
                      InkWell(
                        onTap: _busy ? null : _image,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            TasklistImage(
                              path: _draft.imagePath,
                              color: kAppPrimary,
                              size: 64,
                            ),
                            Positioned(
                              right: -6,
                              bottom: -2,
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: Colors.grey.shade300,
                                  ),
                                ),
                                child: const Icon(Icons.edit, size: 14),
                              ),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: _busy ? null : _image,
                        child: const Text('Cambia immagine'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Titolo',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ValueListenableBuilder<TextEditingValue>(
                        valueListenable: _title,
                        builder: (context, value, _) => TextFormField(
                          controller: _title,
                          enabled: !_busy,
                          autofocus: widget.existing == null,
                          decoration: InputDecoration(
                            filled: widget.existing == null,
                            fillColor: value.text.isEmpty
                                ? const Color(0xFFFFF6CE)
                                : Colors.white,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 14,
                            ),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Inserisci un titolo'
                              : null,
                        ),
                      ),
                    ),
                    if (canVoice) ...[
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 48,
                        height: 48,
                        child: FilledButton(
                          onPressed: _busy ? null : _voice,
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1565C0),
                            padding: EdgeInsets.zero,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: const Icon(Icons.mic_none, size: 25),
                        ),
                      ),
                    ],
                  ],
                ),
                if (canVoice)
                  const Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: EdgeInsets.only(top: 4),
                      child: Text(
                        'Inserisci con la voce',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF60758D),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 14),
                Text(
                  'Inserita il ${DateFormat('dd/MM/yyyy · HH:mm').format(_draft.createdAt)}',
                  style: const TextStyle(fontSize: 13, color: Colors.black54),
                ),
                const SizedBox(height: 12),
                Card(
                  color: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                  child: ListTile(
                    onTap: _busy ? null : _appearance,
                    leading: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Color(_draft.backgroundColor),
                            border: Border.all(color: Colors.grey.shade300),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Color(_draft.foregroundColor),
                            borderRadius: BorderRadius.circular(6),
                          ),
                        ),
                      ],
                    ),
                    title: const Text(
                      'Personalizza colori',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right,
                      color: kAppPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Voci della tasklist',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                if (_items.isEmpty)
                  Container(
                    padding: const EdgeInsets.all(18),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.shade300),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Text(
                      'Nessuna voce',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                if (_voiceReview)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text(
                      'Controlla le voci riconosciute prima di confermare.',
                      style: TextStyle(color: kAppPrimary),
                    ),
                  ),
              ],
            ),
            itemBuilder: (context, i) {
              final item = _items[i];
              return ReorderableDelayedDragStartListener(
                key: ObjectKey(item),
                index: i,
                enabled: !_busy,
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border.all(color: Colors.grey.shade300),
                    borderRadius: BorderRadius.vertical(
                      top: i == 0 ? const Radius.circular(12) : Radius.zero,
                      bottom: i == _items.length - 1
                          ? const Radius.circular(12)
                          : Radius.zero,
                    ),
                  ),
                  child: ListTile(
                    leading: Checkbox(
                      value: item.done,
                      onChanged: _busy
                          ? null
                          : (v) => setState(
                              () => _items[i] = TaskItem(
                                item.text,
                                done: v ?? false,
                              ),
                            ),
                    ),
                    title: Text(
                      item.text,
                      style: TextStyle(
                        decoration: item.done
                            ? TextDecoration.lineThrough
                            : null,
                        color: item.done ? Colors.black54 : Colors.black87,
                      ),
                    ),
                    onTap: _busy ? null : () => _editItem(i),
                    trailing: IconButton(
                      tooltip: 'Rimuovi voce',
                      onPressed: _busy
                          ? null
                          : () => setState(() => _items.removeAt(i)),
                      icon: const Icon(Icons.close, color: Colors.black54),
                    ),
                  ),
                ),
              );
            },
            footer: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                TextField(
                  controller: _new,
                  enabled: !_busy,
                  onSubmitted: (_) => _add(),
                  decoration: InputDecoration(
                    labelText: 'Aggiungi voce',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    suffixIcon: IconButton(
                      tooltip: 'Aggiungi voce',
                      icon: const Icon(Icons.add),
                      onPressed: _busy ? null : _add,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
