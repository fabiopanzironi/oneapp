import 'package:flutter/material.dart';
import '../../utils/attivita_form_utils.dart';
import '../../app/app_colors.dart';
import 'attivita_accordion.dart';
import 'activity_notes_field.dart';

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
                    validator:(v)=>v!=null && v.trim().isNotEmpty && parseAttivitaImporto(v)==null?'Inserisci un importo valido':null,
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
              child: ActivityNotesField(
                controller: notesController,
                showMicrophone: showNotesMicrophone,
                onMicrophone: onNotesMicrophone,
              ),
            ),
  ];
