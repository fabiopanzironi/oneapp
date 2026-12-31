import 'package:flutter/material.dart';

import '../../app/app_colors.dart';

/// Category keys are normalized for legacy databases with different casing.
String dashboardCategoryKey(String value) => value.trim().toLowerCase();

bool matchesDashboardCategory(String category, Set<String> selected) =>
    selected.isEmpty || selected.contains(dashboardCategoryKey(category));

Map<String, String> dashboardCategoryOptions(Iterable<String> names) {
  final values = <String, String>{};
  for (final name in names) {
    final key = dashboardCategoryKey(name);
    values.putIfAbsent(
      key,
      () => key.isEmpty ? 'Senza categoria' : name.trim(),
    );
  }
  return values;
}

/// A cancelled sheet leaves the current filter unchanged. An empty set
/// returned by Applica means all categories.
Future<Set<String>?> showDashboardCategoryFilter(
  BuildContext context, {
  required Map<String, String> categories,
  required Set<String> selected,
}) {
  final entries = categories.entries.toList();
  final draft = selected.intersection(categories.keys.toSet());

  return showModalBottomSheet<Set<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (context) => StatefulBuilder(
      builder: (context, update) => SafeArea(
        top: false,
        child: FractionallySizedBox(
          heightFactor: 0.68,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Filtra per categoria',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: draft.isEmpty
                          ? null
                          : () => update(draft.clear),
                      child: const Text('Azzera'),
                    ),
                  ],
                ),
                const Divider(height: 1),
                Expanded(
                  child: entries.isEmpty
                      ? const Center(
                          child: Text('Nessuna categoria disponibile'),
                        )
                      : ListView.builder(
                          itemCount: entries.length,
                          itemBuilder: (_, i) {
                            final item = entries[i];
                            return CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              controlAffinity: ListTileControlAffinity.leading,
                              activeColor: kAppPrimary,
                              title: Text(item.value),
                              value: draft.contains(item.key),
                              onChanged: (checked) => update(() {
                                if (checked == true) {
                                  draft.add(item.key);
                                } else {
                                  draft.remove(item.key);
                                }
                              }),
                            );
                          },
                        ),
                ),
                const Divider(height: 1),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        draft.isEmpty
                            ? 'Tutte le categorie'
                            : '${draft.length} selezionate',
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1565C0),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                      ),
                      onPressed: () =>
                          Navigator.pop(context, Set<String>.of(draft)),
                      child: const Text('Applica'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
