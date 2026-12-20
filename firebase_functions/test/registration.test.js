const {test} = require("node:test");
const assert = require("node:assert/strict");
const vm = require("node:vm");
const fs = require("node:fs");
const path = require("node:path");
const {createRequire} = require("node:module");
const requireFromIndex = createRequire(path.join(__dirname, "../index.js"));

function fixture({ missingTemplate = false, plainText = false } = {}) {
  const docs = new Map(), messages = [];
  let failed = false;
  const deletion = Symbol("delete");
  const snapshot = key => ({ exists: docs.has(key), data: () => docs.get(key) });
  const merge = (key, changes) => {
    const data = {...docs.get(key)};
    for (const [k,v] of Object.entries(changes)) {
      if (v === deletion) delete data[k]; else data[k] = v;
    }
    docs.set(key,data);
  };
  const makeRef = key => ({key, get: async () => snapshot(key), update: async v => merge(key,v)});
  const db = {
    collection: collection => ({doc: id => makeRef(collection + "/" + id)}),
    runTransaction: async callback => {
      const queued = [];
      const tx = {
        get: async ref => snapshot(ref.key),
        getAll: async (...refs) => refs.map(r => snapshot(r.key)),
        set: (r,v) => queued.push(() => docs.set(r.key,v)),
        create: (r,v) => queued.push(() => docs.set(r.key,v)),
        update: (r,v) => queued.push(() => merge(r.key,v)),
      };
      const result = await callback(tx);
      queued.forEach(f => f());
      return result;
    },
  };
  class HttpsError extends Error { constructor(code,message) {super(message); this.code=code;} }
  const modules = {
    "node:fs": {existsSync: () => false},
    "firebase-functions/v2/https": {onCall: (_, fn) => fn, HttpsError},
    "firebase-functions/v2/firestore": {onDocumentCreated: (_, fn) => fn},
    "firebase-functions/params": {defineSecret: () => ({value: () => "sample-test-secret-never-used-in-production"})},
    "firebase-admin/app": {initializeApp: () => {}},
    "firebase-admin/firestore": {getFirestore: () => db,
      FieldValue: {delete: () => deletion, serverTimestamp: () => new Date()},
      Timestamp: {fromMillis: n => ({toDate: () => new Date(n)})}},
    nodemailer: {createTransport: options => ({
      sendMail: async message => {
        if (failed) throw new Error("mock SMTP failure");
        assert.equal(options.host,"smtps.aruba.it");
        assert.equal(options.secure,true);
        messages.push(message);
        return {accepted:[message.to.address]};
      },
    })},
  };
  const mod = {exports:{}};
  const source = fs.readFileSync(path.join(__dirname, "../index.js"),"utf8");
  vm.runInNewContext(source,{
    require: name => {
      if (missingTemplate && name === "./emails/minimal_email") {
        throw new Error("mock missing optional template");
      }
      return modules[name] || requireFromIndex(name);
    },
    exports: mod.exports, module:mod, Buffer, console,
    __dirname: path.join(__dirname, ".."),
    process: {env: {
      AINAPP_EMAIL_MINIMAL: plainText ? "false" : "true",
      ARUBA_SMTP_USER: "info@ainapp.it",
      ARUBA_SMTP_PASS: "mock-smtp-password",
      AINAPP_OTP_SECRET: "sample-test-secret-never-used-in-production",
    }},
  });
  const request = data => ({data,rawRequest:{ip:"192.0.2.1"}});
  return {api: mod.exports, docs, messages, request, makeRef, fail: () => {failed=true;}};
}

test("OTP via email; confirmation only after successful verification; idempotent retry", async () => {
  const f=fixture();
  const email="prova@example.com";
  const send=await f.api.sendRegistrationCodeEmail(f.request({nome:"Mario",cognome:"Rossi",email}));
  assert.equal(send.ok,true);
  assert.equal(Object.keys(send).sort().join(","),"challengeId,ok");
  assert.equal(f.messages.length,1);
  assert.equal(f.messages[0].to.address,email);
  const code=f.messages[0].text.match(/è: (\d{5})/)[1];
  assert.match(f.messages[0].subject,/Codice di verifica registrazione/);
  assert.ok(f.messages[0].html.includes(code));
  assert.match(f.messages[0].html,/Verifica il tuo indirizzo email/);
  assert.match(f.messages[0].html,/cid:ainapp-logo@ainapp.it/);
  const logo=f.messages[0].attachments[0];
  assert.equal(logo.cid,"ainapp-logo@ainapp.it");
  assert.ok(Buffer.isBuffer(logo.content));
  assert.equal(logo.path,undefined);
  assert.equal(logo.content.subarray(0,8).toString("hex"),"89504e470d0a1a0a");
  assert.ok(logo.content.length < 64000);

  const verify = code => f.api.verifyRegistrationCode(f.request({email,challengeId:send.challengeId,code}));
  assert.equal([...f.docs.keys()].filter(k=>k.startsWith("ainapp_registrations/")).length,0);
  await assert.rejects(verify(code==="12345"?"54321":"12345"),/Codice non valido/);
  assert.equal(f.messages.length,1);
  assert.equal((await verify(code)).ok,true);
  assert.equal((await verify(code)).ok,true);
  const keys=[...f.docs.keys()].filter(k=>k.startsWith("ainapp_registrations/"));
  assert.equal(keys.length,1);
  const event={data:{ref:f.makeRef(keys[0])},params:{accountId:keys[0].split("/")[1]}};
  await f.api.notifyAinappRegistration(event);
  await f.api.notifyAinappRegistration(event);
  assert.equal(f.messages.length,2);
  assert.equal(f.messages[1].to.address,"info@ainapp.it");
  assert.match(f.messages[1].text,/Email verificata: prova@example.com/);
  assert.doesNotMatch(f.messages[1].text,/Codice generato/);
  assert.equal(f.messages[1].html,undefined);
});

test("SMTP failure does not create verified account", async () => {
  const f=fixture(); f.fail();
  await assert.rejects(f.api.sendRegistrationCodeEmail(f.request({
    nome:"Mario",cognome:"Rossi",email:"prova@example.com",
  })),/Invio email non riuscito/);
  const challenge=[...f.docs.entries()].find(([k])=>k.startsWith("ainapp_registration_challenges/"))[1];
  assert.equal(challenge.status,"failed");
  assert.equal(challenge.hash,undefined);
  await assert.rejects(f.api.verifyRegistrationCode(f.request({
    email:"prova@example.com",challengeId:challenge.challengeId,code:"12345",
  })),/Codice scaduto/);
  assert.equal(f.messages.length,0);
});

test("cooldown, wrong-attempt limit and expiry",async () => {
  const f=fixture();
  const data={nome:"Mario",cognome:"Rossi",email:"prova@example.com"};
  const send=await f.api.sendRegistrationCodeEmail(f.request(data));
  await assert.rejects(f.api.sendRegistrationCodeEmail(f.request(data)),/Attendi un minuto/);
  const code=f.messages[0].text.match(/è: (\d{5})/)[1];
  const verify=c=>f.api.verifyRegistrationCode(f.request({email:data.email,challengeId:send.challengeId,code:c}));
  for(let i=0;i<5;i++) await assert.rejects(verify(code==="12345"?"54321":"12345"),/Codice non valido/);
  await assert.rejects(verify(code),/Troppi tentativi/);
  const challenge=[...f.docs.entries()].find(([k])=>k.startsWith("ainapp_registration_challenges/"))[1];
  challenge.expiresAt=Date.now()-1;
  await assert.rejects(verify(code),/Codice scaduto/);
});

test("Missing template sends original OTP text exactly once and verification succeeds", async () => {
  const f=fixture({missingTemplate:true});
  const email="prova@example.com";
  const send=await f.api.sendRegistrationCodeEmail(f.request({nome:"Mario",cognome:"Rossi",email}));
  assert.equal(f.messages.length,1);
  assert.equal(f.messages[0].html,undefined);
  assert.equal(f.messages[0].attachments,undefined);
  const code=f.messages[0].text.match(/è: (\d{5})/)[1];
  assert.equal((await f.api.verifyRegistrationCode(f.request({email,challengeId:send.challengeId,code}))).ok,true);
});
test("Feature switch keeps original plain-text delivery", async () => {
  const f=fixture({plainText:true});
  await f.api.sendRegistrationCodeEmail(f.request({nome:"Mario",cognome:"Rossi",email:"prova@example.com"}));
  assert.equal(f.messages.length,1);
  assert.equal(f.messages[0].html,undefined);
});
test("HTML escapes recipient name and keeps OTP intact", () => {
  const {buildMinimalEmail}=requireFromIndex("./emails/minimal_email");
  const msg=buildMinimalEmail('<b>Mario & "Rossi"</b>',"48291");
  assert.match(msg.html,/&lt;b&gt;Mario &amp; &quot;Rossi&quot;&lt;\/b&gt;/);
  assert.doesNotMatch(msg.html,/<b>Mario/);
  assert.match(msg.html,/48291/);
  assert.match(msg.html,/Valido per 10 minuti/);
});
