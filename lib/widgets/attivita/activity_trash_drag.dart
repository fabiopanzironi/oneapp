import 'package:flutter/material.dart';

import '../../app/app_colors.dart';
import '../../models/scadenza.dart';

/// Un tap continua ad aprire la scheda; soltanto la pressione prolungata
/// avvia il trascinamento. Il rilascio fuori dal bersaglio non cambia i dati.
class ActivityTrashDraggable extends StatelessWidget {
  final Scadenza activity;
  final Widget child;
  final bool enabled;
  final VoidCallback onStarted;
  final VoidCallback onEnded;
  final ValueChanged<DragUpdateDetails>? onUpdate;

  const ActivityTrashDraggable({
    super.key,
    required this.activity,
    required this.child,
    required this.onStarted,
    required this.onEnded,
    this.onUpdate,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    if (activity.id == null) return child;
    return LongPressDraggable<Scadenza>(
      data: activity,
      maxSimultaneousDrags: enabled ? 1 : 0,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      onDragStarted: onStarted,
      onDragUpdate: onUpdate,
      onDragEnd: (_) => onEnded(),
      onDraggableCanceled: (_, __) => onEnded(),
      feedback: Transform.translate(
        offset: const Offset(-100, -30),
        child: Material(
          color: Colors.white,
          elevation: 8,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 200,
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              border: Border.all(color: kAppPrimary, width: 2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              children: [
                const Icon(Icons.drag_indicator, color: kAppPrimary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    activity.titolo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: child),
      child: child,
    );
  }
}

class ActivityTrashTarget extends StatelessWidget {
  final ValueChanged<Scadenza> onDropped;
  const ActivityTrashTarget({super.key, required this.onDropped});

  @override
  Widget build(BuildContext context) {
    return DragTarget<Scadenza>(
      key: const ValueKey('activity-trash-target'),
      onWillAcceptWithDetails: (details) => details.data.id != null,
      onAcceptWithDetails: (details) => onDropped(details.data),
      builder: (context, candidates, rejected) {
        final highlighted = candidates.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          width: 92,
          height: 122,
          margin: const EdgeInsets.only(right: 6),
          decoration: BoxDecoration(
            color: kAppDanger,
            border: Border.all(color: kAppDanger, width: 2),
            borderRadius: BorderRadius.circular(18),
            boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 12)],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.delete,
                size: 38,
                color: Colors.white,
              ),
              const SizedBox(height: 6),
              Text(
                highlighted ? 'Rilascia\nqui' : 'Cestino',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
