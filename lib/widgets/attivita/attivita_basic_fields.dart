import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'attivita_image_picker.dart';

/// Campi comuni con la stessa geometria del ListView originale.
List<Widget> buildAttivitaBasicFields({
  required BuildContext context,
  required String? imagePath,
  required VoidCallback onImageTap,
  required TextEditingController titleController,
  required DateTime dueDate,
  required ValueChanged<DateTime> onDateChanged,
  required List<String> catItems,
  required String? category,
  required VoidCallback onAddCategory,
  required VoidCallback onManageCategories,
  required ValueChanged<String?> onCategoryChanged,
}) => [
            Center(child: AttivitaImageBadge(imagePath: imagePath, onTap: onImageTap)),
            const SizedBox(height: 14),
            const Text(
              'Titolo',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
            ),
            const SizedBox(height: 6),
            TextFormField(
              controller: titleController,
              decoration: InputDecoration(
                hintText: 'Es. Bolletta luce',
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
              validator: (v) => (v == null || v.trim().isEmpty) ? 'Inserisci un titolo' : null,
            ),
            const SizedBox(height: 14),
            const Text(
              'Data di scadenza',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
            ),
            const SizedBox(height: 6),
            InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: dueDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2040),
                );
                if (picked != null && context.mounted) onDateChanged(picked);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.calendar_today_outlined, color: Color(0xFF1565C0), size: 20),
                    const SizedBox(width: 12),
                    Text(
                      DateFormat('dd/MM/yyyy').format(dueDate),
                      style: const TextStyle(fontSize: 15.5, color: Colors.black87),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Categoria',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Colors.black87),
                  ),
                ),
                InkWell(
                  onTap: onAddCategory,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      '+ Nuova',
                      style: TextStyle(color: Color(0xFF1565C0), fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                  ),
                ),
                InkWell(
                  onTap: onManageCategories,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      'Gestisci',
                      style: TextStyle(color: Colors.black54, fontWeight: FontWeight.w500, fontSize: 13),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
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
              items: catItems.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
              onChanged: onCategoryChanged,
            ),
            const SizedBox(height: 16),
  ];
