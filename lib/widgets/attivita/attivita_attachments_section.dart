import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../../services/attachments/allegato_attivita_helper.dart';
import 'attivita_accordion.dart';

class AttivitaAttachmentsSection extends StatelessWidget {
  final List<String> paths;
  final bool isOpen, editing;
  final Map<String, bool> existsOnDisk;
  final VoidCallback onToggle;
  final ValueChanged<int?> onChoose;
  final ValueChanged<int> onRemove;
  final void Function(String, int)? onOpen;

  const AttivitaAttachmentsSection({
    super.key, required this.paths, required this.isOpen,
    required this.onToggle, required this.onChoose, required this.onRemove,
    this.editing = false, this.existsOnDisk = const {}, this.onOpen,
  });

  @override
  Widget build(BuildContext context) => AttivitaAccordion(
    icon: Icons.attach_file,
    title: paths.isNotEmpty
        ? 'Allegati (${paths.length}/${AllegatoAttivitaHelper.maxAllegati})'
        : 'Allegati (max 3)',
    isOpen: isOpen,
    onToggle: onToggle,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: editing ? _editRows() : _newRows(),
    ),
  );

  List<Widget> _newRows() => [
                  if (paths.isEmpty)
                    Text(
                      'Nessun file allegato (max 3: PDF, PNG, Word, Excel, TXT, HTML)',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                    )
                  else
                    ...List.generate(paths.length, (index) {
                      final item = paths[index];
                      final nomeItem = item.split(RegExp(r'[/\\]')).last;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${index + 1}. $nomeItem',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              tooltip: 'Sostituisci',
                              onPressed: () => onChoose(index),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: kAppDanger, size: 20),
                              onPressed: () => onRemove(index),
                            ),
                          ],
                        ),
                      );
                    }),
                  if (paths.length < AllegatoAttivitaHelper.maxAllegati)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => onChoose(null),
                        icon: const Icon(Icons.upload_file, size: 18),
                        label: Text(paths.isNotEmpty ? 'Aggiungi allegato' : 'Allega'),
                      ),
                    ),
  ];

  List<Widget> _editRows() => [
                  if (paths.isEmpty)
                    InkWell(
                      onTap: () => onChoose(null),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          'Tocca per allegare fino a 3 file (PDF, Word, Excel, PNG, JPG, TXT, HTML)',
                          style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
                        ),
                      ),
                    )
                  else
                    ...List.generate(paths.length, (index) {
                      final pathItem = paths[index];
                      final nomeItem = pathItem.split(RegExp(r'[/\\]')).last;
                      final esiste = existsOnDisk[pathItem] ?? true;
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: InkWell(
                                onTap: () => onOpen?.call(pathItem, index),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${index + 1}. $nomeItem',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1565C0),
                                      ),
                                    ),
                                    Text(
                                      esiste
                                          ? 'Tocca per aprire, inviare o riallegare'
                                          : 'File non trovato sul disco (selezionalo di nuovo)',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: esiste ? Colors.black54 : kAppDanger,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: () => onChoose(index),
                              child: const Text('Cambia'),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close, color: kAppDanger, size: 20),
                              onPressed: () => onRemove(index),
                            ),
                          ],
                        ),
                      );
                    }),
                  if (paths.length < AllegatoAttivitaHelper.maxAllegati)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => onChoose(null),
                        icon: const Icon(Icons.add, size: 18),
                        label: Text(paths.isEmpty ? 'Allega file' : 'Aggiungi allegato'),
                      ),
                    ),
  ];
}
