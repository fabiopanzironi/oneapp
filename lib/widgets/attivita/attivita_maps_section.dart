import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/app_colors.dart';
import '../../services/activities/activity_maps.dart';
import 'attivita_accordion.dart';

class AttivitaMapsSection extends StatelessWidget {
  final TextEditingController controller;
  final bool isOpen;
  final VoidCallback onToggle;
  const AttivitaMapsSection({super.key, required this.controller,
    required this.isOpen, required this.onToggle});

  @override
  Widget build(BuildContext context) => AttivitaAccordion(
    icon: Icons.location_on_outlined,
    title: 'Google Maps',
    isOpen: isOpen,
    onToggle: onToggle,
    child: ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Coordinate o link Google Maps'),
          const SizedBox(height: 8),
          LayoutBuilder(builder: (context, constraints) {
            final field = TextFormField(
              controller: controller,
              keyboardType: TextInputType.url,
              validator: ActivityMaps.validate,
              decoration: const InputDecoration(
                hintText: 'Incolla coordinate o link',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
            );
            final paste = FilledButton.tonalIcon(
              style: FilledButton.styleFrom(
                backgroundColor: kAppAccentSoft,
                foregroundColor: kAppPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              ),
              icon: const Icon(Icons.content_paste, size: 18),
              label: const Text('Incolla'),
              onPressed: () async {
                final data = await Clipboard.getData(Clipboard.kTextPlain);
                if (!context.mounted) return;
                final text = data?.text?.trim();
                if (text == null || text.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Nessun testo negli appunti.')),
                  );
                  return;
                }
                controller.text = text;
              },
            );
            if (constraints.maxWidth < 280 ||
                MediaQuery.textScalerOf(context).scale(14) > 18) {
              return Column(crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [field, const SizedBox(height: 8), paste]);
            }
            return Row(crossAxisAlignment: CrossAxisAlignment.start,
              children: [Expanded(child: field), const SizedBox(width: 8), paste]);
          }),
          if (ActivityMaps.uriFor(value.text) != null)
            TextButton.icon(
              onPressed: () => ActivityMaps.open(context, value.text),
              icon: const Icon(Icons.open_in_new, size: 18),
              label: const Text('Apri in Google Maps'),
            )
          else
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: Text('Es. 41.9028, 12.4964', style: TextStyle(fontSize: 12)),
            ),
        ],
      ),
    ),
  );
}
