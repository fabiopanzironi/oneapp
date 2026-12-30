import 'package:flutter/material.dart';

/// Tre righe visibili, con scorrimento indipendente dal modulo.
class ActivityNotesField extends StatefulWidget {
  final TextEditingController controller;
  final bool showMicrophone;
  final bool enabled;
  final VoidCallback? onMicrophone;

  const ActivityNotesField({
    super.key,
    required this.controller,
    this.showMicrophone = false,
    this.enabled = true,
    this.onMicrophone,
  });

  @override
  State<ActivityNotesField> createState() => _ActivityNotesFieldState();
}

class _ActivityNotesFieldState extends State<ActivityNotesField> {
  final _focus = FocusNode();
  final _scroll = ScrollController();

  @override
  void dispose() {
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Scrollbar(
        controller: _scroll,
        thumbVisibility: true,
        thickness: 4,
        radius: const Radius.circular(4),
        child: TextFormField(
          controller: widget.controller,
          enabled: widget.enabled,
          focusNode: _focus,
          scrollController: _scroll,
          minLines: 3,
          maxLines: 3,
          keyboardType: TextInputType.multiline,
          textInputAction: TextInputAction.newline,
          onTapOutside: (_) => _focus.unfocus(),
          decoration: const InputDecoration(
            hintText: 'Aggiungi note o dettagli aggiuntivi (opzionale)...',
            border: OutlineInputBorder(),
            contentPadding: EdgeInsets.fromLTRB(12, 12, 20, 12),
          ),
        ),
      ),
      if (widget.showMicrophone)
        ListenableBuilder(
          listenable: _focus,
          builder: (_, __) => _focus.hasFocus
            ? const SizedBox.shrink()
            : Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: IconButton.filled(
                    tooltip: 'Detta le note',
                    onPressed: widget.onMicrophone,
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFF1565C0),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    icon: const Icon(Icons.mic_none),
                  ),
                ),
              ),
        ),
    ],
  );
}
