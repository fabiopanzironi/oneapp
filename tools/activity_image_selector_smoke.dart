import '../lib/services/activities/activity_image_selector.dart';
import '../lib/services/voice/voice_activity_parser.dart';

void check(bool result, String label) {
  if (!result) throw StateError(label);
  print('OK $label');
}

void main() {
  // Known paths from CategoryService preset definitions; additional
  // hypothetical names simulate an extended device catalog.
  const car = 'assets/images/012_auto.png';
  const health = 'assets/images/049_primo_soccorso.png';
  const house = 'assets/images/011_casa.png';
  const phone = 'assets/images/032_smartphone.png';
  const receipt = 'assets/images/004_ricevuta.png';
  const wallet = 'assets/images/003_portafoglio.png';
  const contract = 'assets/images/006_contratto.png';
  const shield = 'assets/images/009_scudo.png';
  const document = 'assets/images/041_documento.png';
  const folder = 'assets/images/042_cartella.png';
  const light = 'assets/images/099_lampadina.png';
  const padel = 'assets/images/100_padel.png';
  const sport = 'assets/images/101_sport.png';
  const dinner = 'assets/images/102_posate.png';
  const base = [
    car,
    health,
    house,
    phone,
    receipt,
    wallet,
    contract,
    shield,
    document,
    folder,
  ];
  String? pick(
    String title, {
    Iterable<String> catalog = base,
    String? category,
    String? categoryImage,
    String? current,
    bool manual = false,
  }) => ActivityImageSelector.choose(
    title: title,
    systemImages: catalog,
    category: category,
    categoryImage: categoryImage,
    currentImage: current,
    userSelected: manual,
  );

  check(pick('Visita dal dentista') == health, 'dentista -> salute');
  check(pick('Revisione auto') == car, 'revisione -> auto');
  check(pick('Pagare bollo auto') == car, 'bollo -> auto');
  check(pick('Ricarica telefono') == phone, 'telefono -> smartphone');
  check(pick('Pagare polizza auto') == shield, 'polizza -> scudo');
  check(
    pick('Pagare bolletta luce') == wallet,
    'luce -> alternativa esistente',
  );
  check(pick('Pagare bolletta gas') == receipt, 'gas -> ricevuta');
  check(pick('Pagare il condominio') == house, 'condominio -> casa');
  check(pick('Pagare affitto') == contract, 'affitto -> contratto');
  check(pick('Pagare TARI') == document, 'imposte -> documento');
  check(
    pick('Bolletta luce', catalog: [...base, light]) == light,
    'prefer specific light asset',
  );
  check(
    pick('Partita di padel', catalog: [...base, sport, padel]) == padel,
    'prefer specific sport asset',
  );
  check(
    pick('Cena al ristorante', catalog: [...base, dinner]) == dinner,
    'restaurant uses existing label',
  );
  check(
    pick('Attività generica', category: 'Salute', categoryImage: health) ==
        health,
    'category fallback',
  );
  check(
    pick('Pagare', category: 'Salute', categoryImage: health) == health,
    'known category outranks generic action',
  );
  check(
    pick('Pagare', category: 'Altro', categoryImage: folder) == receipt,
    'generic topic outranks default folder',
  );
  check(
    pick('Revisione auto', category: 'Altro', categoryImage: folder) == car,
    'title outranks default category',
  );
  check(
    pick('Revisione auto', current: '/data/user/photo.jpg', manual: true) ==
        '/data/user/photo.jpg',
    'manual photo preserved',
  );
  check(
    pick('Revisione auto', current: house, manual: true) == house,
    'manual system image preserved',
  );
  check(
    pick('Revisione auto', manual: true) == null,
    'manual removal preserved',
  );
  check(pick('Attività generica') == folder, 'neutral fallback');
  check(
    pick('Attività generica', current: car) == folder,
    'stale automatic icon is replaced by neutral fallback',
  );
  check(
    pick('Revisione auto', catalog: [folder]) == folder,
    'missing icon never fabricated',
  );
  check(
    pick('Revisione auto', catalog: const [], current: phone) == phone,
    'failed catalog preserves current',
  );
  check(
    pick('Attività generica', catalog: ['assets/other/auto.png']) == null,
    'outside catalog rejected',
  );
  check(
    pick('Attività generica', categoryImage: 'assets/images/nonexistent.png') ==
        folder,
    'missing category image rejected',
  );
  final draft = VoiceActivityParser.parse(
    'visita medica domani alle nove',
    now: DateTime(2026, 12, 24),
    categories: ['Altro'],
  );
  check(
    draft.complete && pick(draft.title) == health,
    'voice parser integration',
  );
}
