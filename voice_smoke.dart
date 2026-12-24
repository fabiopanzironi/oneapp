import 'lib/services/voice/voice_activity_parser.dart';
void main(){
 final now=DateTime(2026,12,24,12);
 VoiceActivityDraft p(String s) => VoiceActivityParser.parse(s,now: now,categories:['Casa','Altro','Lavoro']);
 void check(bool result, String label) {if(!result) throw StateError(label); print('OK $label');}
 var d=p('ricordami di pagare la bolletta domani alle nove e trenta');
 check(d.complete && d.title=='Pagare la bolletta' && d.date==DateTime(2026,12,25) && d.hour==9 && d.minute==30,'relative date and spoken hour');
 d=p('pagare bolletta il quindici gennaio alle 18:30 categoria casa 75 euro');
 check(d.complete && d.date==DateTime(2027,1,15) && d.hour==18 && d.minute==30 && d.category=='Casa' && d.amount==75,'date, category, amount');
 d=p('riunione il 15 gennaio duemilaventisette alle tre di pomeriggio');
 check(d.complete && d.date==DateTime(2027,1,15) && d.hour==15,'spoken year and afternoon');
 for(final s in ['riunione domani dopodomani alle 10','riunione domani','riunione oggi alle 9','riunione 31/02/2027 alle 9','riunione domani alle 27','riunione domani alle 9 ogni settimana','riunione domani alle 9 categoria sconosciuta','crea una nuova attivita domani alle nove']){
   check(!p(s).complete,'blocked: $s');
 }
 d=p('pagare bolletta tra tre giorni alle dieci e mezza');
 check(d.complete && d.date==DateTime(2026,12,27) && d.hour==10 && d.minute==30,'days and half-hour');
 d=p('riunione lunedi alle dieci trenta');
 check(d.complete && d.date==DateTime(2026,12,28) && d.minute==30,'weekday and hour without conjunction');
}
