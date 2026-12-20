# Ainapp – Invito alla registrazione dopo 2 attività

## Comportamento
- Dopo il salvataggio della seconda attività contrassegnata Eseguita, compare un invito facoltativo una sola volta.
- Più tardi non blocca nessuna attività; la voce Altre funzioni > Registrati ad Ainapp resta disponibile.
- Registrati apre il form con nome, cognome ed email. Invio codice spedisce il codice a 5 cifre tramite Aruba.
- Il codice è generato e verificato dal server, scade dopo 10 minuti; massimo 5 tentativi, reinvio dopo almeno 60 secondi.
- La registrazione locale viene marcata attiva solo quando il server conferma il codice. Un eventuale precedente stato di registrazione di prova non vale come email verificata.
- Una nuova registrazione verificata crea un record Firestore e avvia l'email amministrativa a info@ainapp.it. Nessun codice viene inviato all'amministratore. Un indirizzo già verificato non genera un altro record di nuovo account.
- Non sono stati aggiunti un login Firebase Authentication, sincronizzazione dell'identità fra dispositivi o blocchi funzionali: l'invito è facoltativo, come richiesto. Le attività rimangono nel database locale anche prima della verifica.

## 1. Sostituzione file
Estrarre questo ZIP nella directory principale del progetto Flutter (quella che contiene pubspec.yaml), sovrascrivendo i file elencati. Non sovrascrivere l'archivio completo del progetto.
Verificare che il progetto originale abbia assets/logo.png e assets/images/: queste cartelle non erano incluse nell'archivio ricevuto e non sono oggetto di questa modifica. Non rigenerare icone o splash screen.

## 2. Attivazione Firebase (necessaria per inviare realmente le email)
Progetto: ainapp-6ebde. Il codice non necessita di google-services.json, perché usa il protocollo HTTPS callable.
Il piano Spark non consente il deploy delle Cloud Functions: occorre accettare consapevolmente Blaze, impostare un budget e avvisi di spesa (gli avvisi non sono un tetto automatico).
Creare il database Cloud Firestore predefinito in modalità produzione (regole client restrittive); scegliere la regione europea adatta prima della creazione. Le collezioni ainapp_registration_challenges, ainapp_registration_rate e ainapp_registrations devono essere inaccessibili direttamente ai client. Non rendere pubblico Firestore: solo le Cloud Functions devono accedervi con il Firebase Admin SDK.
Consigliato: configurare una policy TTL sul campo deleteAfter per i due gruppi di collezioni ainapp_registration_challenges e ainapp_registration_rate per eliminare automaticamente challenge e contatori obsoleti. Conservare solo i dati delle registrazioni verificate per il periodo appropriato e predisporre l'informativa privacy.

## 3. Segreti SMTP
Aruba: smtps.aruba.it, porta 465, SSL/TLS, autenticazione con info@ainapp.it.
La password non deve comparire nell'app, in Git, nello ZIP o in chat. Se la casella ha verifica in due passaggi, usare la password per programmi di posta generata da Aruba.
Con Node.js 22 e Firebase CLI installati, aprire un terminale nella directory principale:
```powershell
firebase login
firebase functions:secrets:set AINAPP_SMTP_PASSWORD --project ainapp-6ebde
firebase functions:secrets:set AINAPP_OTP_SECRET --project ainapp-6ebde
```
Alla prima richiesta inserire la password Aruba direttamente nel terminale. Alla seconda, un segreto casuale lungo almeno 32 caratteri (generarlo nel proprio ambiente, ad esempio node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"). Non condividere questi valori.

## 4. Deploy e compilazione
```powershell
cd firebase_functions
npm install
npm test
cd ..
firebase deploy --only functions --project ainapp-6ebde
flutter clean
flutter pub get
flutter test test/registration_invitation_test.dart
flutter build apk --release
```
L'ID progetto è già configurato nel codice. Installare il nuovo APK sopra quello esistente con la stessa firma per non perdere i dati locali.

## 5. Verifica pratica
- Con un profilo non registrato, completare 1 attività: nessun popup.
- Completare la seconda: invito. Più tardi permette di continuare.
- Dal menu Altre funzioni scegliere Registrati ad Ainapp. Inserire un proprio indirizzo di prova.
- Premere Invia codice, verificare ricezione (anche spam) e inserire un codice errato: non si attiva.
- Inserire quello giusto: account attivo, record in Firestore e notifica su info@ainapp.it.
- Verificare che il successivo utilizzo non ripresenti l'invito.
- Testare anche l'assenza di rete e il reinvio.

Limitazioni: test backend simulati verificati, ma non è stato eseguito il deploy live né provato SMTP realmente. Flutter SDK non disponibile nel workspace di lavoro. Le notifiche di Firestore sono ritentate in caso di errore SMTP, ma l'accettazione SMTP non garantisce l'effettiva consegna; in casi di retry eccezionali la notifica potrebbe arrivare più di una volta. Controllare confirmationStatus nelle registrazioni Firestore. Il flusso ha limiti per indirizzo, IP e giorno, ma prima di pubblicare su larga scala si raccomanda di integrare ulteriori difese anti-abuso (ad esempio App Check) e monitorare i costi.
