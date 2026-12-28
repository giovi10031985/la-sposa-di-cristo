# La Sposa di Cristo

Uno spazio cristiano per la lettura della Parola, la preghiera, la crescita spirituale e la condivisione fraterna.

**Sito:** https://giovi10031985.github.io/la-sposa-di-cristo/

## Funzioni presenti

- Home con guida ai primi passi per visitatori e utenti registrati, collegamenti diretti a Bibbia, Community e account e anteprima privata delle ultime riflessioni personali.
- Accesso e registrazione con comando facoltativo per mostrare o nascondere la password.
- Spazi Community e Testimonianze con revisione prima della pubblicazione.
- Sezione «Ti ascolto» con messaggi e risposte anonimi o con nome scelto, revisione preventiva, segnalazioni riservate e area privata per consultare o ritirare i propri contenuti ancora in attesa.
- Bibbia Martini: indice dei 73 libri del canone cattolico, lettura dei capitoli e ricerca di versetti.
- Diario spirituale personale, con possibilità di mantenere private le riflessioni o condividerle volontariamente.
- Intenzioni di preghiera personali e richieste inviate alla Community, con bacheca pubblica anonima delle richieste approvate, possibilità di unirsi alla preghiera con un segno anonimo e conteggio aggregato (senza mostrare i nomi), elenco privato delle richieste inviate, stato della revisione, cancellazione delle proprie richieste ed esportazione personale completa, inclusi i commenti personali.
- Community con commenti sottoposti a moderazione, elenco privato dei commenti inviati dal proprio account, stato della revisione e possibilità di cancellare i propri commenti; richieste di preghiera sottoposte a moderazione con gestione personale analoga. Le richieste di aiuto concreto in «Accanto a te» restano private e possono proseguire in una conversazione riservata tra richiedente e moderatore, con avvisi per i nuovi messaggi.
- Testimonianze con revisione prima della pubblicazione.
- Unica sezione **Preghiera guidata** che riunisce adorazione e preghiera personale: versetto guida, meditazione silenziosa di cinque minuti con timer, lode, ringraziamento, affidamento, intercessione e preghiera conclusiva. Il timer si mette automaticamente in pausa quando si cambia sezione o si lascia la pagina.
- Stanze della comunità con tre tipologie selezionabili: adorazione e lode, preghiera insieme e studio biblico. La creazione e la consultazione delle stanze sono distinte dall'audio in diretta, che resta in preparazione fino alla configurazione e ai test LiveKit.

## Tecnologie

- Frontend: HTML, CSS e JavaScript.
- Autenticazione e database: Supabase.
- Hosting: GitHub Pages.
- Testo biblico: Bibbia Martini (1769–1781), in pubblico dominio; dati strutturati di Giovanni Novelli – Parola Viva, con licenza [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/deed.it). Fonte e condizioni: https://parolaviva.art/opendata.

## Verifiche e limiti noti

- La navigazione principale mostra una sezione alla volta, con icone ed etichette: su schermi grandi usa un menu laterale fisso, mentre su telefono si dispone in una griglia compatta a cinque colonne. La Home mostra le ultime riflessioni personali dell'utente autenticato; la Community resta la bacheca delle riflessioni pubblicate da tutti e le Testimonianze rimangono in una sezione distinta. I controlli interattivi hanno un'altezza minima adatta al tocco e i campi di testo usano una dimensione che evita lo zoom automatico indesiderato su molti telefoni. I collegamenti interni aggiornano l'indirizzo, rispettano l'apertura in nuove schede e supportano la cronologia Indietro/Avanti. La compilazione e distribuzione GitHub Pages della modifica sono riuscite; resta da completare il collaudo visivo e funzionale su browser e telefono.

- Le ultime modifiche alla sezione Bibbia includono un limite di attesa di 15 secondi per le richieste, controlli sui dati ricevuti e indicatori di caricamento accessibili e rispetto della preferenza di movimento ridotto anche quando un versetto viene trasferito nel diario. La distribuzione GitHub Pages delle modifiche al codice è stata completata con successo.
- Le funzioni di «Ti ascolto», le segnalazioni e le conversazioni riservate di «Accanto a te» sono implementate nel frontend e nei controlli database; restano da eseguire prove end-to-end con account distinti e ruoli diversi.
- La presenza delle funzioni nel codice non sostituisce le prove reali: non è ancora stato completato un collaudo end-to-end da browser e telefono.
- Il caricamento dei testi biblici dipende dal servizio esterno Parola Viva; la disponibilità dell'API deve essere verificata durante il collaudo.
- Le funzioni audio non devono essere considerate operative finché configurazione, interfaccia e test descritti sotto non sono completati.

## Stato delle stanze audio

Le stanze di adorazione e lode, preghiera insieme e studio biblico possono essere create e consultate. La partecipazione audio in diretta è **in preparazione e non è ancora collaudata**. Nel frontend è presente l'interfaccia per entrare, ascoltare con microfono inizialmente spento, attivare il microfono e uscire; le Edge Function Supabase gestiscono i token e la chiusura delle stanze. L'attivazione richiede la configurazione sicura dei segreti LiveKit e prove reali di accesso, audio, permessi, disconnessione e moderazione. Non inserire mai chiavi o segreti nel repository.

## Privacy e sicurezza

Il progetto usa Supabase Auth e Row Level Security per separare i contenuti personali da quelli pubblici e limitare le operazioni di moderazione. Le riflessioni sono pubblicate solo con scelta esplicita dell'autore. Le funzioni di moderazione `SECURITY DEFINER` restano eseguibili solo da utenti autenticati e verificano nel database l'appartenenza al gruppo dei moderatori; i controlli Supabase le segnalano comunque perché sono funzioni privilegiate esposte tramite RPC. Le tabelle del gruppo moderatori sono nello schema privato, con RLS attiva e senza accesso diretto ai ruoli pubblici.

**Prima di aprire il servizio a un pubblico più ampio**, completare l'informativa privacy con i dati reali del titolare, i recapiti, le basi giuridiche, i tempi di conservazione e le modalità di esercizio dei diritti. Effettuare inoltre un collaudo manuale completo con account reali. Attivare anche la protezione Supabase contro password compromesse nelle impostazioni Auth: il controllo del progetto la segnala ancora come disattivata.

## Controlli automatici

- A ogni modifica su `main` e a ogni pull request vengono verificati gli ID HTML duplicati, i collegamenti interni senza destinazione, la presenza di una voce di navigazione per ogni sezione e di una sola voce attiva iniziale, le etichette accessibili dei campi, gli attributi `alt` delle immagini, la protezione dei link che aprono nuove schede, la sintassi degli script JavaScript inline, l'uso esplicito di un tipo valido per ogni pulsante, i riferimenti accessibili dei contatori di caratteri, il blocco di versione del client Supabase, il recupero e aggiornamento password, i controlli mostra/nascondi password, la destinazione sicura del recupero account, l'assenza di metodi DOM di inserimento HTML non sicuri e le protezioni di privacy del frontend e i controlli sull'esportazione: la copia deve essere limitata all'account autenticato, verificare che la sessione sia ancora valida e includere diario, intenzioni, testimonianze, richieste di preghiera e commenti del proprietario. Il client è fissato alla versione `2.121.0` per evitare aggiornamenti automatici non verificati.
- I controlli sono eseguiti da GitHub Actions nel workflow `Controlli statici`; non sostituiscono il collaudo visivo e funzionale su browser e telefono.

## Sviluppo

Il frontend attuale è contenuto in `index.html`. Le modifiche pubblicate sul branch `main` vengono distribuite tramite GitHub Pages.

- L'area Account include il recupero della password tramite email e un modulo dedicato per impostarne una nuova dopo il collegamento di recupero. La nuova password va confermata prima del salvataggio e può essere mostrata o nascosta su richiesta. Il flusso usa Supabase Auth e mostra messaggi generici per non rivelare se un indirizzo email è registrato.
- Il modulo di registrazione chiede di confermare la password prima di inviare i dati a Supabase Auth, così da intercettare eventuali errori di digitazione.

## Configurazione necessaria prima delle registrazioni pubbliche

Il codice frontend per registrazione, conferma email e recupero password è presente, ma la consegna delle email non è ancora pronta per un pubblico esterno. Il servizio SMTP predefinito di Supabase è destinato allo sviluppo e invia soltanto a indirizzi autorizzati del team. Prima di aprire le iscrizioni:

1. Configurare un provider SMTP transazionale (per esempio Resend, Brevo, Postmark, SendGrid o AWS SES) in **Supabase → Authentication → Emails → SMTP Settings**. Verificare il dominio mittente e configurare SPF, DKIM e DMARC presso il provider.
2. In **Authentication → URL Configuration**, impostare come Site URL `https://giovi10031985.github.io/la-sposa-di-cristo/` e consentire lo stesso URL tra i redirect URL. I flussi di registrazione e recupero password lo usano come destinazione.
3. In **Authentication → Sign In / Providers → Email**, mantenere attiva la conferma dell'indirizzo email.
4. Attivare **Leaked Password Protection** nelle impostazioni di sicurezza delle password, se disponibile per il piano del progetto. Il controllo Supabase segnala attualmente questa protezione come disattivata.
5. Configurare una protezione **CAPTCHA** per Supabase Auth (ad esempio Cloudflare Turnstile o hCaptcha): abilitare il provider nelle impostazioni Auth, conservare la chiave segreta solo in Supabase e integrare nel frontend il relativo widget usando la sola site key pubblica e passando il token ai flussi Auth supportati. Verificare registrazione, accesso e recupero password. È una misura importante contro bot e abuso del servizio email.
6. Eseguire prove con account di test: registrazione, ricezione e apertura della conferma, accesso, richiesta di recupero, apertura del link e salvataggio della nuova password. Non usare account personali reali per le prove distruttive.

Non salvare credenziali SMTP, chiavi API o segreti nel repository o nel codice frontend: inserirli esclusivamente nelle impostazioni protette del provider e di Supabase. Finché SMTP e prove email non sono completati, non considerare verificata la registrazione pubblica.
