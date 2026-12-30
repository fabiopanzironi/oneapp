import 'package:flutter/material.dart';

/// Body and fixed confirmation footer share the keyboard-adjusted viewport.
/// Kept the original class name for callers and older modules.
class CompactConfirmation extends StatelessWidget {
  final Widget child;
  final VoidCallback? onConfirm;
  const CompactConfirmation({super.key, required this.child, required this.onConfirm});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: child),
      Material(
        color: Colors.white,
        child: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1565C0),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(46),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: onConfirm,
            child: const Text('Conferma', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ),
      ),
    ],
  );
}
