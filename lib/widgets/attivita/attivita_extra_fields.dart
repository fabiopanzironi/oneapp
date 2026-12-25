import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import 'attivita_accordion.dart';

List<Widget> buildAttivitaExtraFields({
  required bool amountOpen,
  required VoidCallback onAmountToggle,
  required TextEditingController amountController,
  required String amountLabel,
  required bool isIncome,
  required ValueChanged<bool> onIncomeChanged,
  required bool notesOpen,
  required VoidCallback onNotesToggle,
  required TextEditingController notesController,
  bool showNotesMicrophone = false,
  VoidCallback? onNotesMicrophone,
}) => [
            AttivitaAccordion(
              icon: Icons.euro,
              title: 'Importo',
              isOpen: amountOpen,
              onToggle: onAmountToggle,
              child: Column(
                children: [
                  TextFormField(
                    controller: amountController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: amountLabel,
                      prefixText: '€ ',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('È un incasso (Entrata)'),
                    activeThumbColor: kAppPrimary,
                    value: isIncome,
                    onChanged: onIncomeChanged,
                  ),
                ],
              ),
            ),
            AttivitaAccordion(
              icon: Icons.description_outlined,
              title: 'Note',
              isOpen: notesOpen,
              onToggle: onNotesToggle,
              child: TextFormField(
                controller: notesController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: 'Aggiungi note o dettagli aggiuntivi (opzionale)...',
                  border: const OutlineInputBorder(),
                  suffixIcon: showNotesMicrophone ? Padding(
                    padding: const EdgeInsets.all(6),
                    child: FilledButton(
                      onPressed: onNotesMicrophone,
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.zero,
                        minimumSize: const Size(42, 42),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      child: const Tooltip(message: 'Detta le note', child: Icon(Icons.mic_none)),
                    ),
                  ) : null,
                ),
              ),
            ),
  ];
