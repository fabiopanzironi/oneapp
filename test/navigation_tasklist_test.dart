import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:ainapp/services/settings/navigation_settings.dart';
import 'package:ainapp/models/tasklist.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Only Dashboard and Calendario are enabled by default; Dashboard cannot move or hide', () {
    expect(NavigationConfig.defaults().visible, [AppSection.dashboard, AppSection.calendario]);
    expect(NavigationConfig.defaults().order, AppSection.values);
    final config = NavigationConfig([AppSection.card, AppSection.dashboard, AppSection.tasklist], [AppSection.tasklist]);
    expect(config.order.first, AppSection.dashboard);
    expect(config.visible, [AppSection.dashboard, AppSection.tasklist]);
  });
  test('First startup only shows Dashboard and Calendario', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = NavigationSettings.instance;
    await settings.load();
    expect(settings.config.value.visible, [AppSection.dashboard, AppSection.calendario]);
  });
  test('Saved navigation configuration is restored', () async {
    SharedPreferences.setMockInitialValues({});
    final settings = NavigationSettings.instance;
    await settings.save(NavigationConfig([AppSection.tasklist, AppSection.calendario, AppSection.card], [AppSection.tasklist, AppSection.calendario]));
    settings.config.value = NavigationConfig.defaults();
    await settings.load();
    expect(settings.config.value.visible, [AppSection.dashboard, AppSection.tasklist, AppSection.calendario]);
  });
  test('Voice draft yields editable list and title', () {
    final draft = parseTasklistDraft('titolo Spesa per cena voci pane poi mozzarella e acqua frizzante');
    expect(draft.title, 'Spesa per cena');
    expect(draft.items, ['Pane', 'Mozzarella', 'Acqua frizzante']);
    expect(parseTasklistDraft('Pane, latte e uova').items, ['Pane','Latte','Uova']);
  });
  test('Separates continuous spoken action verbs without punctuation', () {
    const expected = ['Compilare il rapportino', 'Inviare email', 'Lavorare il task 8655'];
    expect(parseTasklistSpeech('Compilare il rapportino Inviare email e Lavorare il task 8655'), expected);
    expect(parseTasklistSpeech('compilare il rapportino inviare email e lavorare il task ottomilaseicentocinquantacinque'), expected);
    expect(parseTasklistSpeech('compilare il rapportino\ninviare email\ne lavorare il task otto sei cinque cinque'), expected);
    expect(parseTasklistSpeech('compilare\nil rapportino inviare email lavorare il task\n8655'), expected);
    expect(parseTasklistSpeech('compilare il rapportino inviare email lavorare il task otto mila sei cento cinquanta cinque'), expected);
  });
  test('Does not split an internal coordinated noun or subordinate action', () {
    expect(parseTasklistSpeech('comprare pane e latte ricordare di chiamare il medico'), ['Comprare pane e latte','Ricordare di chiamare il medico']);
    expect(parseTasklistDraft('chiamare alle 14:30').items, ['Chiamare alle 14:30']);
  });
  test('Guided voice uses pauses, not verbs, and drops stop commands', () {
    expect(parseGuidedTasklistItems('comprare pane e latte\ninviare email\nlavorare il task otto sei cinque cinque\ngrazie\nnon aggiungere'), [
      'Comprare pane e latte', 'Inviare email', 'Lavorare il task 8655',
    ]);
    expect(parseGuidedTasklistItems('dire grazie al cliente\nstop\naltro'), ['Dire grazie al cliente']);
    expect(parseGuidedTasklistItems('STOP'), isEmpty);
  });
  test('Reordering item JSON preserves original date and checkbox state', () {
    final original = AinappTasklist(title: 'Viaggio', createdAt: DateTime(2026, 12, 26, 15), items: const [
      TaskItem('Documenti', done:true), TaskItem('Valigia'), TaskItem('Biglietto'),
    ]);
    final sorted = original.copyWith(items: [original.items[2], original.items[0], original.items[1]]);
    final read = AinappTasklist.fromMap(sorted.toMap());
    expect(read.createdAt, original.createdAt);
    expect(read.items.map((e)=>e.text), ['Biglietto','Documenti','Valigia']);
    expect(read.items.map((e)=>e.done), [false,true,false]);
  });
  test('Tasklist database map retains checkbox state', () {
    final source = AinappTasklist(id: 1, title: 'Viaggio', createdAt: DateTime(2026, 12, 26, 15, 0), items: const [TaskItem('documenti', done:true),TaskItem('valigia')], imagePath: 'assets/images/083_valigia.png', backgroundColor: 0xFFE3F2FD, foregroundColor: 0xFF0D47A1);
    final restored = AinappTasklist.fromMap({...source.toMap(), 'id': 1});
    expect(restored.title, source.title);
    expect(restored.createdAt, source.createdAt);
    expect(restored.items.map((e) => e.done), [true,false]);
    expect(restored.imagePath, source.imagePath);
    expect(restored.backgroundColor, source.backgroundColor);
    expect(restored.foregroundColor, source.foregroundColor);
    final old = {...source.toMap()}..remove('image_path')..remove('background_color')..remove('foreground_color');
    expect(AinappTasklist.fromMap(old).backgroundColor, AinappTasklist.defaultBackground);
    expect(AinappTasklist.fromMap(old).foregroundColor, AinappTasklist.defaultForeground);
  });
}
