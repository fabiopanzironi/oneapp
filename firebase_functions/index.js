const fs = require("node:fs");
const path = require("node:path");
const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { initializeApp } = require("firebase-admin/app");
const { getFirestore, FieldValue, Timestamp } = require("firebase-admin/firestore");
const { randomInt, randomBytes, createHash, createHmac, timingSafeEqual } = require("node:crypto");
const nodemailer = require("nodemailer");

const localEnvPath = path.join(__dirname, ".env.local");
if (fs.existsSync(localEnvPath) && typeof process.loadEnvFile === "function") {
  process.loadEnvFile(localEnvPath);
}

initializeApp();
const db = getFirestore();

const readEnv = (name, fallback = "") => {
  const val = process.env[name];
  return typeof val === "string" && val.length > 0 ? val : fallback;
};

const MAILBOX = readEnv("ARUBA_SMTP_USER", "info@ainapp.it");
const SMTP_HOST = readEnv("ARUBA_SMTP_HOST", "smtps.aruba.it");
const SMTP_PORT = Number(readEnv("ARUBA_SMTP_PORT", "465")) || 465;
const SMTP_FROM = readEnv("ARUBA_SMTP_FROM", MAILBOX);
const getSmtpPassword = () => readEnv("AINAPP_SMTP_PASSWORD", readEnv("ARUBA_SMTP_PASS"));
const getOtpSecret = () => readEnv("AINAPP_OTP_SECRET", readEnv("OTP_PEPPER"));

const REGION = "europe-west1";
const TEN_MINUTES = 10 * 60 * 1000;
const DAY = 24 * 60 * 60 * 1000;
const MAX_ATTEMPTS = 5;
const digest = value => createHash("sha256").update(value).digest("hex");
const codeHash = (challenge, code) =>
  createHmac("sha256", getOtpSecret()).update(challenge + ":" + code).digest("hex");
const equalHash = (a, b) => typeof a === "string" && a.length === b.length &&
  timingSafeEqual(Buffer.from(a, "utf8"), Buffer.from(b, "utf8"));
const validEmail = email => email.length <= 254 && /^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(email);
const clean = value => typeof value === "string" ? value.trim() : "";
const maskEmail = email => {
  const [local, domain] = String(email || "").split("@");
  if (!local || !domain) return "";
  return `${local.slice(0, 2)}***@${domain}`;
};

const sender = () => nodemailer.createTransport({
  host: SMTP_HOST,
  port: SMTP_PORT,
  secure: SMTP_PORT === 465,
  auth: { user: MAILBOX, pass: getSmtpPassword() },
  connectionTimeout: 10000,
  greetingTimeout: 10000,
  socketTimeout: 20000,
});

const sendMail = async (recipient, subject, text, meta = {}, rich = {}) => {
  const transport = sender();
  const result = await transport.sendMail({
    from: { name: "Ainapp", address: SMTP_FROM },
    to: { address: recipient },
    replyTo: MAILBOX,
    envelope: {
      from: MAILBOX,
      to: recipient,
    },
    subject,
    text,
    ...(rich.html ? { html: rich.html, attachments: rich.attachments } : {}),
  });

  console.info(JSON.stringify({
    event: "smtp_send_result",
    ...meta,
    smtpHost: SMTP_HOST,
    smtpPort: SMTP_PORT,
    from: SMTP_FROM,
    envelopeFrom: MAILBOX,
    recipientDomain: recipient.split("@")[1] || "",
    recipientMasked: maskEmail(recipient),
    accepted: result.accepted,
    rejected: result.rejected,
    response: result.response,
    messageId: result.messageId,
  }));

  if (!result.accepted || result.accepted.length === 0) {
    throw new Error("SMTP recipient not accepted");
  }
};

function rateRef(kind, id, today) {
  return db.collection("ainapp_registration_rate").doc(kind + "_" + digest(id) + "_" + today);
}

exports.sendRegistrationCodeEmail = onCall({
  region: REGION, maxInstances: 3, timeoutSeconds: 60,
}, async request => {
  const nome = clean(request.data?.nome);
  const cognome = clean(request.data?.cognome);
  const email = clean(request.data?.email).toLowerCase();
  if (!nome || !cognome || nome.length > 80 || cognome.length > 80 ||
      !validEmail(email)) {
    throw new HttpsError("invalid-argument", "Inserisci nome, cognome e un indirizzo email valido.");
  }
  const now = Date.now();
  const day = new Date(now).toISOString().slice(0, 10);
  const emailId = digest(email);
  const ref = db.collection("ainapp_registration_challenges").doc(emailId);
  const challengeId = randomBytes(24).toString("hex");
  const code = String(randomInt(10000, 100000));
  const rates = [
    { ref: rateRef("email", email, day), max: 5 },
    { ref: rateRef("ip", request.rawRequest?.ip || "unknown", day), max: 20 },
    { ref: rateRef("global", "all", day), max: 200 },
  ];
  await db.runTransaction(async tx => {
    const [old, ...counts] = await tx.getAll(ref, ...rates.map(r => r.ref));
    if (now - (old.data()?.requestedAt || 0) < 60000) {
      throw new HttpsError("resource-exhausted", "Attendi un minuto prima di richiedere un altro codice.");
    }
    for (let i = 0; i < rates.length; i++) {
      if ((counts[i].data()?.count || 0) >= rates[i].max) {
        throw new HttpsError("resource-exhausted", "Limite di invii raggiunto. Riprova domani.");
      }
    }
    tx.set(ref, {
      challengeId, nome, cognome, email, hash: codeHash(challengeId, code),
      requestedAt: now, expiresAt: now + TEN_MINUTES, attempts: 0,
      status: "sending", deleteAfter: Timestamp.fromMillis(now + DAY),
    });
    for (let i = 0; i < rates.length; i++) {
      tx.set(rates[i].ref, {
        count: (counts[i].data()?.count || 0) + 1,
        deleteAfter: Timestamp.fromMillis(now + 2 * DAY),
      });
    }
  });
  try {
    let rich = {};
    if (readEnv("AINAPP_EMAIL_MINIMAL", "true").toLowerCase() !== "false") {
      try {
        const { buildMinimalEmail } = require("./emails/minimal_email");
        rich = buildMinimalEmail(nome, code);
      } catch (_) {
        // The original OTP email remains usable even if the optional template fails.
        console.warn(JSON.stringify({ event: "otp_email_template_fallback", challengeId }));
      }
    }
    await sendMail(
      email,
      "Ainapp – Codice di verifica registrazione",
      [
        "Ciao " + nome + ",", "",
        "Il tuo codice di verifica Ainapp è: " + code, "",
        "Il codice è valido per 10 minuti. Inseriscilo nell’app per attivare il tuo account.",
        "Se non hai richiesto la registrazione, ignora questo messaggio.",
        "", "Ainapp",
      ].join("\n"),
      {
        flow: "registration_otp",
        challengeId,
      },
      rich
    );
  } catch (error) {
    await db.runTransaction(async tx => {
      const current = await tx.get(ref);
      if (current.data()?.challengeId === challengeId) {
        tx.update(ref, { status: "failed", hash: FieldValue.delete() });
      }
    });
    console.error(JSON.stringify({
      event: "otp_email_failed",
      flow: "registration_otp",
      challengeId,
      smtpHost: SMTP_HOST,
      smtpPort: SMTP_PORT,
      mailbox: MAILBOX,
      smtpFrom: SMTP_FROM,
      recipientDomain: email.split("@")[1] || "",
      recipientMasked: maskEmail(email),
      name: error?.name,
      code: error?.code || "SMTP_ERROR",
      command: error?.command,
      response: error?.response,
      responseCode: error?.responseCode,
      rejected: error?.rejected,
      rejectedErrors: error?.rejectedErrors,
      message: error?.message,
    }));
    throw new HttpsError("unavailable", "Invio email non riuscito. Riprova tra un minuto.");
  }
  const activated = await db.runTransaction(async tx => {
    const current = await tx.get(ref);
    if (current.data()?.challengeId !== challengeId) return false;
    tx.update(ref, { status: "sent" });
    return true;
  });
  if (!activated) throw new HttpsError("aborted", "È stato richiesto un nuovo codice. Riprova.");
  return { ok: true, challengeId };
});

exports.verifyRegistrationCode = onCall({
  region: REGION, maxInstances: 3, timeoutSeconds: 30,
}, async request => {
  const email = clean(request.data?.email).toLowerCase();
  const challengeId = clean(request.data?.challengeId);
  const code = clean(request.data?.code);
  if (!validEmail(email) || !/^[a-f0-9]{48}$/.test(challengeId) || !/^\d{5}$/.test(code)) {
    throw new HttpsError("invalid-argument", "Inserisci il codice ricevuto via email.");
  }
  const now = Date.now();
  const emailId = digest(email);
  const ref = db.collection("ainapp_registration_challenges").doc(emailId);
  const accountRef = db.collection("ainapp_registrations").doc(emailId);
  const result = await db.runTransaction(async tx => {
    const [snapshot, account] = await tx.getAll(ref, accountRef);
    const data = snapshot.data();
    if (!data || data.challengeId !== challengeId || data.expiresAt < now) return "expired";
    if (!["sent", "verified"].includes(data.status)) return "expired";
    if (data.attempts >= MAX_ATTEMPTS) return "locked";
    if (!equalHash(data.hash, codeHash(challengeId, code))) {
      tx.update(ref, { attempts: data.attempts + 1 });
      return "invalid";
    }
    if (data.status === "verified") return "ok";
    if (!account.exists) {
      tx.create(accountRef, {
        nome: data.nome, cognome: data.cognome, email: data.email,
        verifiedAt: Timestamp.fromMillis(now),
        confirmationStatus: "pending",
      });
    }
    tx.update(ref, { status: "verified" });
    return "ok";
  });
  if (result === "expired") throw new HttpsError("failed-precondition", "Codice scaduto o non più valido. Richiedine uno nuovo.");
  if (result === "locked") throw new HttpsError("resource-exhausted", "Troppi tentativi. Richiedi un nuovo codice.");
  if (result === "invalid") throw new HttpsError("invalid-argument", "Codice non valido. Controlla le 5 cifre.");
  return { ok: true };
});

exports.notifyAinappRegistration = onDocumentCreated({
  document: "ainapp_registrations/{accountId}",
  region: REGION,
  maxInstances: 2,
  retry: true,
}, async event => {
  const ref = event.data?.ref;
  if (!ref) return;
  const snapshot = await ref.get();
  const data = snapshot.data();
  if (!data || data.confirmationStatus === "sent") return;
  await sendMail(
    MAILBOX,
    "Ainapp – Nuovo account verificato",
    [
      "Nuova registrazione confermata su Ainapp.", "",
      "Nome: " + data.nome,
      "Cognome: " + data.cognome,
      "Email verificata: " + data.email,
      "Data: " + data.verifiedAt.toDate().toISOString(),
      "", "Registrazione completata con codice di verifica.",
    ].join("\n"),
    {
      flow: "admin_notification",
      accountId: event.params.accountId,
    }
  );
  await ref.update({
    confirmationStatus: "sent",
    confirmationSentAt: FieldValue.serverTimestamp(),
  });
});
