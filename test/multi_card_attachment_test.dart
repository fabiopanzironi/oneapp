import 'package:ainapp/models/fedelta_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Legacy images retain the cover and are promoted to attachments', () {
    final old = FedeltaCard.fromMap({
      'id': 42, 'nome': 'Patente', 'codice': '', 'imagePath': 'fronte.jpg',
      'sortOrder': 3,
    });
    expect(old.attachments, ['fronte.jpg']);
    expect(old.imagePath, 'fronte.jpg');
    expect(FedeltaCard.fromMap(old.toMap()).attachments, ['fronte.jpg']);
  });

  test('Cover changes do not remove or reorder the attachments', () {
    final card = FedeltaCard(nome: 'Patente', codice: '',
      imagePath: 'fronte.jpg', filePaths: ['fronte.jpg', 'retro.jpg', 'certificato.pdf']);
    final edited = card.copyWith(imagePath: 'retro.jpg', filePaths: card.attachments);
    final loaded = FedeltaCard.fromMap(edited.toMap());
    expect(loaded.attachments, ['fronte.jpg', 'retro.jpg', 'certificato.pdf']);
    expect(loaded.imagePath, 'retro.jpg');
  });

  test('Replacing a cropped attachment affects only that attachment', () {
    final card = FedeltaCard(nome: 'Card', codice: '',
      imagePath: 'retro.jpg', filePaths: ['fronte.jpg', 'retro.jpg']);
    final edited = card.replaceAttachment('retro.jpg', 'retro_crop.png');
    expect(edited.attachments, ['fronte.jpg', 'retro_crop.png']);
    expect(edited.imagePath, 'retro_crop.png');
    final editedOther = edited.replaceAttachment('fronte.jpg', 'fronte_crop.png');
    expect(editedOther.imagePath, 'retro_crop.png');
    expect(editedOther.attachments, ['fronte_crop.png', 'retro_crop.png']);
  });

  test('Removing cover selects remaining file; removing all clears it', () {
    final card = FedeltaCard(nome: 'Card', codice: '',
      imagePath: 'a.jpg', filePaths: ['a.jpg', 'b.jpg']);
    final one = card.copyWith(filePaths: ['b.jpg'], imagePath: 'b.jpg');
    expect(one.attachments, ['b.jpg']);
    expect(one.imagePath, 'b.jpg');
    final empty = one.copyWith(filePaths: [], clearImage: true);
    expect(empty.attachments, isEmpty);
    expect(empty.imagePath, isNull);
  });
}
