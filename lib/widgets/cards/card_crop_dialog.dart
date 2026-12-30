import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class CardCropDialog extends StatefulWidget {
  final File imageFile;
  final bool documentMode;

  const CardCropDialog({super.key, required this.imageFile, this.documentMode = false});

  @override
  State<CardCropDialog> createState() => _CardCropDialogState();
}

class _CardCropDialogState extends State<CardCropDialog> {
  final TransformationController _ctrl = TransformationController();
  final GlobalKey _cropViewportKey = GlobalKey();
  bool _saving = false;
  int _quarterTurns = 0;
  bool _portrait = true;

  void _rotateCard() {
    if (_saving) return;
    setState(() => _quarterTurns = (_quarterTurns + 1) % 4);
    _ctrl.value = Matrix4.identity();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _salvaRitaglio() async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (!await widget.imageFile.exists()) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('File immagine originale non trovato.')),
          );
        }
        return;
      }

      final boundary =
          _cropViewportKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Impossibile acquisire l\'area di ritaglio.')),
          );
        }
        return;
      }

      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final dpr = MediaQuery.of(context).devicePixelRatio;
      final pixelRatio = (dpr < 2.0 ? 2.0 : dpr).clamp(2.0, 3.0);
      final ui.Image rendered = await boundary.toImage(pixelRatio: pixelRatio);
      final ByteData? byteData = await rendered.toByteData(format: ui.ImageByteFormat.png);
      rendered.dispose();

      if (byteData == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Errore nella codifica dell\'immagine ritagliata.')),
          );
        }
        return;
      }

      final appDir = await getApplicationDocumentsDirectory();
      final cropDir = Directory(p.join(appDir.path, widget.documentMode ? 'documenti' : 'cards_ritagliate'));
      if (!await cropDir.exists()) {
        await cropDir.create(recursive: true);
      }

      final outPath = p.join(
        cropDir.path,
        'card_crop_${DateTime.now().millisecondsSinceEpoch}.png',
      );
      final outFile = File(outPath);
      await outFile.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

      if (!mounted) return;
      Navigator.of(context).pop(outFile.path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Errore durante il salvataggio del ritaglio: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Text(widget.documentMode ? 'Ritaglia Documento' : 'Ritaglia Card'),
          actions: [
            TextButton(
              onPressed: _saving ? null : _salvaRitaglio,
              child: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text(
                      'Salva',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
            ),
          ],
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  widget.documentMode ? 'Trascina e pizzica per inquadrare il documento' : 'Trascina e pizzica per inquadrare la card nel riquadro',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                Flexible(child: AspectRatio(
                  aspectRatio: widget.documentMode ? (_portrait ? 0.707 : 1.414) : 1.586,
                  child: Container(
                    decoration: BoxDecoration(
                      border: Border.all(color: const Color(0xFFF5B800), width: 2.5),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: RepaintBoundary(
                        key: _cropViewportKey,
                        child: Container(
                          color: Colors.black,
                          child: InteractiveViewer(
                            transformationController: _ctrl,
                            minScale: 0.5,
                            maxScale: 5.0,
                            boundaryMargin: const EdgeInsets.all(120),
                            child: Center(
                              child: RotatedBox(
                                quarterTurns: _quarterTurns,
                                child: Image.file(
                                  widget.imageFile,
                                  fit: BoxFit.contain,
                                  filterQuality: FilterQuality.high,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      onPressed: _saving ? null : _rotateCard,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: const BorderSide(color: Colors.white54),
                      ),
                      icon: const Icon(Icons.rotate_right),
                      label: const Text('Ruota'),
                    ),
                    if (widget.documentMode)
                      OutlinedButton.icon(
                        onPressed: _saving ? null : () {
                          setState(() => _portrait = !_portrait);
                          _ctrl.value = Matrix4.identity();
                        },
                        icon: const Icon(Icons.aspect_ratio, color: Colors.white),
                        label: Text(_portrait ? 'Orizzontale' : 'Verticale',
                          style: const TextStyle(color: Colors.white)),
                      ),
                    TextButton.icon(
                      onPressed: _saving ? null : () => _ctrl.value = Matrix4.identity(),
                      icon: const Icon(Icons.refresh, color: Colors.white70),
                      label: const Text(
                        'Ripristina inquadratura',
                        style: TextStyle(color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
