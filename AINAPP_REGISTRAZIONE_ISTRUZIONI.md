# Ainapp – Firebase Authentication nativa (Build 49)

Le istruzioni precedenti per inviare un codice OTP tramite SMTP e Cloud
Functions sono superate. Non attivare Blaze, non aggiungere un account di
fatturazione, non installare o distribuire le vecchie Functions. Il file
`firebase.json` configura soltanto le regole Firestore. Non è necessario
creare un sito o un'app Firebase Web, né attivare Firebase Hosting per Ainapp.
La conferma email e il recupero password aprono il gestore standard di Firebase
nel browser; non è una pagina web creata o pubblicata da Fabio.

## Configurazione già eseguita nella console (da verificare sul telefono)

- Progetto `ainapp-6ebde`, piano **Spark**, senza fatturazione collegata.
- Authentication: Email/password attivo, modello verifica email italiano,
  mittente Ainapp e modello di recupero password in italiano.
- App Android `com.oneapp.one_app` registrata. Il file di configurazione client
  fornito è in `android/app/google-services.json`. Non contiene password admin.
- Firestore: mantenere le regole già pubblicate; `ainapp_admins/{UID}` deve
  contenere `enabled: true` per l'UID del solo amministratore autorizzato.
  Non creare o modificare tali documenti dall'app.
- Le precedenti tre Cloud Functions non sono più necessarie. Non ridistribuirle.

## Uso in Ainapp

In Menu > Impostazioni > Account Ainapp si può creare un account con nome,
cognome, email e password, o accedere a uno esistente. Premendo Registrati,
Firebase crea l'account e manda un link di verifica, non un codice numerico.
Aprire il link, tornare nell'app e premere Ho confermato la mia email. In caso
in cui l'email non arrivi, controllare spam e riprovare dopo almeno 60 secondi.
Il pulsante Continua senza registrarti permette di uscire in qualsiasi fase.
Si può richiedere il recupero password, cambiare nome, confermare una nuova
email, uscire o eliminare l'account. Il vecchio contatto registrato con il
sistema OTP non è un'identità Firebase Auth: occorre registrarsi nuovamente
se non si dispone già di un account Auth. Nessun limite alle attività locali.
Il database, le immagini, i documenti e i task non sono sincronizzati online.

Accesso amministratore: dieci tocchi su logo/nome Ainapp nella Dashboard,
email e password dell'account amministratore già creato nella console. Il gesto
apre solo la finestra; i permessi di pubblicazione dipendono da Firebase e dal
documento admin Firestore. Il login admin è separato dall'account utente.
I messaggi sono pubblici e scaricati circa ogni 10 minuti a app aperta (anche
al ritorno in primo piano se trascorsi 10 minuti). Non usare il feed per dati
riservati: anche i messaggi programmati possono essere leggibili via API.
Lo storico già letto si conserva sul telefono anche senza registrazione.

## Quote e sicurezza

Spark interrompe o limita le operazioni quando le quote gratuite applicabili
sono esaurite: non si passa automaticamente a Blaze e non si fattura l'eccesso
finché il progetto rimane sul piano Spark senza fatturazione. Esaurimento quote
può impedire temporaneamente registrazioni, invii email o comunicazioni, anche
in seguito ad abusi. Le funzioni locali continuano. Il limite locale al reinvio
non è un limite server e non impedisce a terzi di saturare il servizio.
Monitorare Utilizzo in Authentication e Firestore e non attivare upgrade a
pagamento. App Check non è implementato in questa build, dunque non abilitare
l'enforcement prima di aver integrato e provato App Check per tutti gli accessi
FireStore (incluso il feed REST pubblico).

Riferimenti ufficiali: https://firebase.google.com/pricing
https://firebase.google.com/docs/auth/flutter/manage-users
https://firebase.google.com/docs/auth/limits

I modelli di email di verifica nativi possono essere personalizzati solo nei
campi consentiti dalla console; il precedente HTML con logo e layout completo
non è ripristinato. La mail parte da Firebase, non da Hotmail.
