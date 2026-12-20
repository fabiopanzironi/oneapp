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
                decoration: const InputDecoration(
                  hintText: 'Aggiungi note o dettagli aggiuntivi (opzionale)...',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
  ];
