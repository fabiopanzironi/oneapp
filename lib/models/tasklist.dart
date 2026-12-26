import 'dart:convert';

class TaskItem {
  const TaskItem(this.text, {this.done = false});
  final String text;
  final bool done;
  Map<String, Object> toMap() => {'text': text, 'done': done};
}

class AinappTasklist {
  static const defaultBackground = 0xFFFFFFFF;
  static const defaultForeground = 0xFF212121;
  const AinappTasklist({
    this.id, required this.title, required this.createdAt, required this.items,
    this.deletedAt, this.completed = false, this.imagePath,
    this.backgroundColor = defaultBackground,
    this.foregroundColor = defaultForeground,
  });
  final int? id;
  final String title;
  final DateTime createdAt;
  final List<TaskItem> items;
  final DateTime? deletedAt;
  final bool completed;
  final String? imagePath;
  final int backgroundColor;
  final int foregroundColor;

  AinappTasklist copyWith({String? title, List<TaskItem>? items,
    bool? completed, String? imagePath, bool clearImage = false,
    int? backgroundColor, int? foregroundColor}) => AinappTasklist(
    id: id, title: title ?? this.title, createdAt: createdAt,
    items: items ?? this.items, deletedAt: deletedAt,
    completed: completed ?? this.completed,
    imagePath: clearImage ? null : imagePath ?? this.imagePath,
    backgroundColor: backgroundColor ?? this.backgroundColor,
    foregroundColor: foregroundColor ?? this.foregroundColor,
  );
  Map<String, Object?> toMap() => {
    'title': title, 'created_at': createdAt.toIso8601String(),
    'items': jsonEncode(items.map((e) => e.toMap()).toList()),
    'completed': completed ? 1 : 0, 'deleted_at': deletedAt?.toIso8601String(),
    'image_path': imagePath, 'background_color': backgroundColor,
    'foreground_color': foregroundColor,
  };
  factory AinappTasklist.fromMap(Map<String, Object?> map) => AinappTasklist(
    id: map['id'] as int?, title: map['title'] as String,
    createdAt: DateTime.parse(map['created_at'] as String),
    items: (jsonDecode(map['items'] as String) as List).map((e) => TaskItem(e['text'] as String, done: e['done'] == true)).toList(),
    completed: map['completed'] == 1,
    deletedAt: DateTime.tryParse(map['deleted_at']?.toString() ?? ''),
    imagePath: map['image_path'] as String?,
    backgroundColor: (map['background_color'] as num?)?.toInt() ?? defaultBackground,
    foregroundColor: (map['foreground_color'] as num?)?.toInt() ?? defaultForeground,
  );
}

// Common action verbs, including the three in the user's example. A conservative
// vocabulary reduces false splits such as "prenotare un campo da giocare".
final _action = RegExp(r"\b(?:compilare|inviare|lavorare|mandare|scrivere|leggere|chiamare|telefonare|contattare|rispondere|verificare|controllare|pagare|acquistare|comprare|prendere|ritirare|portare|consegnare|preparare|completare|finire|iniziare|aprire|chiudere|aggiornare|sistemare|organizzare|prenotare|fissare|ricordare|cercare|stampare|firmare|scaricare|caricare|registrare|salvare|rivedere|correggere|modificare|creare|eliminare|inserire|eseguire|testare|analizzare|programmare|fare|andare|passare|lavare|pulire|ordinare|spedire|incontrare|riparare|cucinare|studiare|raccogliere|ritornare|disdire|rinnovare|confermare|trasferire|compila|invia|lavora|manda|scrivi|leggi|chiama|controlla|paga|compra|ritira|porta|prepara|completa|aggiorna|sistema|prenota|stampa|firma|salva|crea|inserisci|esegui|fai|vai)\b", caseSensitive: false);
final _hardSeparator = RegExp(r'[,;\n]+|\.(?=\s|$)|\s+(?:e poi|poi|dopodiché|dopodiche|successivamente|infine|punto nuovo|nuovo punto|prossima voce|altra voce)(?:\s+|$)', caseSensitive: false);
final _leadingCommand = RegExp(r'^(?:crea|registra|aggiungi)\s+(?:una )?(?:tasklist|task list|lista|elenco)(?:\s+di)?\s*[:,-]?\s*', caseSensitive: false);
final _connector = RegExp(r'\b(?:e|ed)\s*$', caseSensitive: false);
final _preposition = RegExp(r'\b(?:da|di|per|a|senza|prima di|dopo aver|per poter|come|che)\s*$', caseSensitive: false);
final _conjunction = RegExp(r'\s+(?:e|ed)\s+', caseSensitive: false);
String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Convert spoken identifiers only when expressly following "task", "ticket"
/// or "numero". The rest of the user's wording is preserved.
String _normalizeIdentifiers(String text) => text.replaceAllMapped(
  RegExp(r'\b(task|ticket|numero)\s+([a-zàèéìòù]+(?:[ -]+[a-zàèéìòù]+){0,7})', caseSensitive: false),
  (m) {
    final words = m[2]!.split(RegExp(r'[ -]+'));
    final digits = {'zero':'0','uno':'1','due':'2','tre':'3','quattro':'4','cinque':'5','sei':'6','sette':'7','otto':'8','nove':'9'};
    // Recognize a single compound Italian cardinal or spaced components before
    // trying individually dictated digits (e.g. otto sei cinque cinque).
    for (var n = words.length; n > 0; n--) {
      final val = _italianCardinal(words.take(n).join('').toLowerCase());
      if (val != null && (n > 1 || !digits.containsKey(words.first.toLowerCase()))) return '${m[1]} $val${n == words.length ? '' : ' ${words.skip(n).join(' ')}'}';
    }
    var count = 0;
    while (count < words.length && digits.containsKey(words[count].toLowerCase())) { count++; }
    if (count > 0) return '${m[1]} ${words.take(count).map((w) => digits[w.toLowerCase()]).join()}${count == words.length ? '' : ' ${words.skip(count).join(' ')}'}';
    return m[0]!;
  },
);
int? _italianCardinal(String raw) {
  final s = raw.replaceAll('é','e');
  const units = {'zero':0,'uno':1,'due':2,'tre':3,'quattro':4,'cinque':5,'sei':6,'sette':7,'otto':8,'nove':9,'dieci':10,'undici':11,'dodici':12,'tredici':13,'quattordici':14,'quindici':15,'sedici':16,'diciassette':17,'diciotto':18,'diciannove':19};
  if (units.containsKey(s)) return units[s];
  if (s.startsWith('mille')) { final r=s.substring(5); final v=r.isEmpty?0:_italianCardinal(r); return v==null?null:1000+v; }
  final mila=s.indexOf('mila');
  if (mila>0) { final a=_italianCardinal(s.substring(0,mila)); final r=s.substring(mila+4); final b=r.isEmpty?0:_italianCardinal(r); return a==null||b==null?null:a*1000+b; }
  final h=RegExp(r'^(due|tre|quattro|cinque|sei|sette|otto|nove)?cento?').firstMatch(s);
  if (h!=null) { final a=h[1]==null?1:units[h[1]]!; final r=s.substring(h.end); final b=r.isEmpty?0:_italianCardinal(r); return b==null?null:a*100+b; }
  const tens={'venti':20,'trenta':30,'quaranta':40,'cinquanta':50,'sessanta':60,'settanta':70,'ottanta':80,'novanta':90};
  for(final entry in tens.entries) { for(final prefix in [entry.key,entry.key.substring(0,entry.key.length-1)]) { if(!s.startsWith(prefix))continue; final r=s.substring(prefix.length); if(r.isEmpty&&prefix==entry.key)return entry.value; final b=units[r]; if(b!=null&&b>0&&b<10)return entry.value+b; } }
  return null;
}

List<String> parseTasklistSpeech(String text) {
  final clean = text.trim().replaceFirst(_leadingCommand, '');
  final output = <String>[];
  // Vosk can detect a pause in the middle of a phrase. Rejoin obvious
  // continuations (only a verb or a trailing article/preposition), but keep
  // separate noun-only lists and distinct action phrases.
  final lines = <String>[];
  for (final line in clean.split(RegExp(r'\n+'))) {
    final next = line.trim();
    if (next.isEmpty) continue;
    if (lines.isNotEmpty) {
      final previous = lines.last.trim();
      final verb = _action.firstMatch(previous);
      final beginsAction = _action.firstMatch(next)?.start == 0 || RegExp(r'^e\s+',caseSensitive:false).hasMatch(next) && _action.hasMatch(next);
      final incomplete = _preposition.hasMatch(previous) || RegExp(r'\b(?:il|lo|la|i|gli|le|un|una|uno|del|della|dei|degli|delle|al|alla|ai|alle|con|nel|nella|task|ticket|numero)\s*$',caseSensitive:false).hasMatch(previous) || (verb!=null && verb.start==0 && verb.end==previous.length);
      if (!beginsAction && incomplete) { lines[lines.length-1] = '$previous $next'; continue; }
    }
    lines.add(next);
  }
  for (final raw in lines.join('\n').split(_hardSeparator)) {
    final chunk = raw.trim().replaceFirst(RegExp(r'^(?:[-•]|\d+[.)])\s*'), '').replaceFirst(RegExp(r'^(?:e|ed)\s+', caseSensitive:false),'');
    if (chunk.isEmpty) continue;
    final matches = _action.allMatches(chunk).toList();
    if (matches.isEmpty) { output.addAll(chunk.split(_conjunction)); continue; }
    var start=0;
    for(final match in matches) {
      if(match.start<=start)continue;
      final previous=chunk.substring(start,match.start).trimRight();
      if(previous.isEmpty||_preposition.hasMatch(previous))continue;
      // Do not separate a verb governed by another action, e.g. "ricordare di chiamare".
      final content=previous.replaceFirst(_connector,'').trim();
      if(content.isNotEmpty){output.add(content);start=match.start;}
    }
    final tail=chunk.substring(start).trim().replaceFirst(_connector,'').trim();
    if(tail.isNotEmpty)output.add(tail);
  }
  return output.map((s)=>s.trim()).where((s)=>s.isNotEmpty).map(_normalizeIdentifiers).map(_capitalize).toList();
}

({String? title, List<String> items}) parseTasklistDraft(String text) {
  final normalized = text.trim().replaceFirst(_leadingCommand, '');
  final delimiter = RegExp(r':(?=\s|[a-zA-Z])|\s+(?:voci|elementi|punti|lista comprende|lista contiene|inizia lista)\s+', caseSensitive: false).firstMatch(normalized);
  if (delimiter != null && delimiter.start > 0) {
    final title = normalized.substring(0, delimiter.start).replaceFirst(RegExp(r'^titolo\s+', caseSensitive: false), '').trim();
    final items = parseTasklistSpeech(normalized.substring(delimiter.end));
    final explicitTitle = RegExp(r'^titolo\s+',caseSensitive:false).hasMatch(normalized);
    if (title.isNotEmpty && items.isNotEmpty && (explicitTitle || !_action.hasMatch(title))) return (title: _capitalize(title), items: items);
  }
  return (title: null, items: parseTasklistSpeech(normalized));
}

/// The native recognizer separates voices by a one-second pause. Keep each
/// resulting phrase intact and in its original order, including conjunctions.
List<String> parseGuidedTasklistItems(String transcript) {
  final items = <String>[];
  for (final raw in transcript.split(RegExp(r'\r?\n'))) {
    final text = raw.trim();
    if (text.isEmpty) continue;
    if (RegExp(r'^(?:stop|grazie)[.!?,;]*$', caseSensitive: false)
        .hasMatch(text)) break;
    items.add(_capitalize(_normalizeIdentifiers(text)));
  }
  return items;
}
