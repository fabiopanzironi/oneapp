import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import 'attivita_image_picker.dart';
import '../../utils/attivita_form_utils.dart';

/// L'immagine è sempre il primo campo, con modifica tramite tap.
Widget buildAttivitaImageField({
  required String? imagePath,
  required VoidCallback onImageTap,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: Center(
    child: AttivitaImageBadge(imagePath: imagePath, onTap: onImageTap),
  ),
);

/// Titolo, data e orario restano fissi subito dopo l’immagine.
List<Widget> buildAttivitaFixedFields({
  required BuildContext context,
  required TextEditingController titleController,
  required DateTime dueDate,
  required ValueChanged<DateTime> onDateChanged,
  required TimeOfDay dueTime,
  required ValueChanged<TimeOfDay> onTimeChanged,
  bool showVoiceInput = false,
  bool autofocusTitle = false,
  bool highlightEmptyTitle = false,
  VoidCallback? onVoiceInput,
}) => [
  const Text(
    'Titolo',
    style: TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: Colors.black87,
    ),
  ),
  const SizedBox(height: 6),
  if (showVoiceInput) ...[
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: _activityTitleField(titleController, autofocus: autofocusTitle, highlightEmpty: highlightEmptyTitle)),
        const SizedBox(width: 8),
        SizedBox(
          width: 48,
          height: 48,
          child: Tooltip(
            message: 'Inserisci con la voce',
            child: FilledButton(
              key: const ValueKey('new-activity-voice'),
              onPressed: onVoiceInput,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1565C0),
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Icon(Icons.mic_none, size: 25),
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: 4),
    const Align(
      alignment: Alignment.centerRight,
      child: Text(
        'Inserisci con la voce',
        style: TextStyle(fontSize: 12, color: Color(0xFF60758D)),
      ),
    ),
  ] else
    _activityTitleField(titleController, autofocus: autofocusTitle, highlightEmpty: highlightEmptyTitle),
  const SizedBox(height: 14),
  buildAttivitaDateTimeFields(context: context, dueDate: dueDate,
    onDateChanged: onDateChanged, dueTime: dueTime, onTimeChanged: onTimeChanged),
  const SizedBox(height: 14),
];

/// Shared by the activity editor and the Dashboard rescheduling dialog.
Widget buildAttivitaDateTimeFields({
  required BuildContext context,
  required DateTime dueDate,
  required ValueChanged<DateTime> onDateChanged,
  required TimeOfDay dueTime,
  required ValueChanged<TimeOfDay> onTimeChanged,
}) => LayoutBuilder(
    builder: (context, constraints) {
      final labelStyle = const TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        color: Colors.black87,
      );
      Widget pickerField({
        required String label,
        required String value,
        required IconData icon,
        required VoidCallback onTap,
      }) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: labelStyle),
          const SizedBox(height: 6),
          Semantics(
            button: true,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 48),
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    Icon(icon, color: const Color(0xFF1565C0), size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        value,
                        style: const TextStyle(
                          fontSize: 15.5,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
      final dateField = pickerField(
        label: 'Data di scadenza',
        value: DateFormat('dd/MM/yyyy').format(dueDate),
        icon: Icons.calendar_today_outlined,
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: dueDate,
            firstDate: dueDate.isBefore(DateTime(2020)) ? DateTime(dueDate.year) : DateTime(2020),
            lastDate: dueDate.isAfter(DateTime(2040, 12, 31)) ? DateTime(dueDate.year, 12, 31) : DateTime(2040, 12, 31),
          );
          if (picked != null && context.mounted) onDateChanged(picked);
        },
      );
      final timeField = pickerField(
        label: 'Orario',
        value: formatAttivitaTime(dueTime),
        icon: Icons.access_time,
        onTap: () async {
          final picked = await showTimePicker(
            context: context,
            initialTime: dueTime,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(alwaysUse24HourFormat: true),
              child: child!,
            ),
          );
          if (picked != null && context.mounted) onTimeChanged(picked);
        },
      );
      // Keep both fields accessible on narrow displays or large text.
      if (constraints.maxWidth < 300 ||
          MediaQuery.textScalerOf(context).scale(15) > 20) {
        return Column(
          children: [dateField, const SizedBox(height: 14), timeField],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 8, child: dateField),
          const SizedBox(width: 12),
          Expanded(flex: 5, child: timeField),
        ],
      );
    },
  );

/// Categoria: selezionabile, ma sempre fissa dopo data e orario.
List<Widget> buildAttivitaCategoryFields({
  required List<String> catItems,
  required String? category,
  required VoidCallback onAddCategory,
  required VoidCallback onManageCategories,
  required ValueChanged<String?> onCategoryChanged,
}) => [
  Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      const Padding(
        padding: EdgeInsets.only(right: 6),
        child: Text(
          'Categoria',
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.black87,
          ),
        ),
      ),
      InkWell(
        onTap: onAddCategory,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(
            '+ Nuova',
            style: TextStyle(
              color: Color(0xFF1565C0),
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
      InkWell(
        onTap: onManageCategories,
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          child: Text(
            'Gestisci',
            style: TextStyle(
              color: Colors.black54,
              fontWeight: FontWeight.w500,
              fontSize: 13,
            ),
          ),
        ),
      ),
    ],
  ),
  const SizedBox(height: 6),
  DropdownButtonFormField<String>(
    key: ValueKey(category),
    isExpanded: true,
    initialValue: catItems.contains(category)
        ? category
        : (catItems.isNotEmpty ? catItems.first : null),
    decoration: InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
    ),
    items: catItems
        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
        .toList(),
    onChanged: onCategoryChanged,
  ),
  const SizedBox(height: 16),
];

Widget _activityTitleField(
  TextEditingController titleController, {
  bool autofocus = false,
  bool highlightEmpty = false,
}) => ValueListenableBuilder<TextEditingValue>(
  valueListenable: titleController,
  builder: (context, value, _) => TextFormField(
    controller: titleController,
    autofocus: autofocus,
    decoration: InputDecoration(
      hintText: 'Es. Bolletta luce',
      filled: highlightEmpty,
      fillColor: highlightEmpty && value.text.isEmpty
          ? const Color(0xFFFFF6CE)
          : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
    ),
    validator: (v) =>
        (v == null || v.trim().isEmpty) ? 'Inserisci un titolo' : null,
  ),
);
