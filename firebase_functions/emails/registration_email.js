const path = require("node:path");

const LOGO_CID = "ainapp-logo@ainapp.it";
const escapeHtml = value => String(value).replace(/[&<>"']/g, char => ({
  "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;",
})[char]);

/** Minimal, inline-style email; retains a plain-text alternative and embeds the logo. */
function buildRegistrationEmail(nome, code) {
  const safeName = escapeHtml(nome);
  const safeCode = escapeHtml(code);
  const subject = "Ainapp – Il tuo codice di verifica";
  const text = [
    "Ainapp", "",
    "Ciao " + nome + ",", "",
    "Inserisci questo codice nell’app per completare la registrazione e attivare il tuo account.", "",
    "Il tuo codice di verifica Ainapp è: " + code, "",
    "Valido per 10 minuti.", "",
    "Se non hai richiesto la registrazione, puoi ignorare questa email.", "",
    "Il team Ainapp",
  ].join("\n");

  const html = `<!doctype html>
<html lang="it">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>Ainapp – Verifica email</title>
</head>
<body style="margin:0;padding:0;background:#eff2f7;font-family:Arial,Helvetica,sans-serif;color:#162338;">
  <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="background:#eff2f7;">
    <tr>
      <td align="center" style="padding:24px 12px;">
        <!--[if mso]><table role="presentation" width="520" cellspacing="0" cellpadding="0"><tr><td><![endif]-->
        <table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:520px;background:#ffffff;border:1px solid #dfe5ee;border-radius:20px;">
          <tr>
            <td align="center" style="padding:24px 24px 28px;">
              <table role="presentation" cellspacing="0" cellpadding="0" align="center" style="margin:0 auto;">
                <tr>
                  <td valign="middle" width="102">
                    <img src="cid:${LOGO_CID}" alt="Logo Ainapp" width="102" height="102" style="display:block;border:0;width:102px;height:102px;">
                  </td>
                  <td valign="middle" style="font-size:30px;font-weight:bold;color:#0d47a1;letter-spacing:-1px;">Ainapp</td>
                  <td width="20">&nbsp;</td>
                </tr>
              </table>
              <h1 style="margin:12px 0 22px;font-size:25px;line-height:1.3;color:#162338;">Verifica il tuo indirizzo email</h1>
              <p style="margin:0 0 14px;font-size:15px;line-height:1.65;color:#475569;">Ciao ${safeName},</p>
              <p style="margin:0 0 24px;font-size:15px;line-height:1.65;color:#475569;">Inserisci questo codice nell’app per completare la registrazione e attivare il tuo account.</p>
              <table role="presentation" width="100%" cellspacing="0" cellpadding="0">
                <tr>
                  <td align="center" style="background:#edf4ff;border:1px solid #d4e5ff;border-radius:12px;padding:22px 10px 22px 18px;font-size:38px;line-height:1.25;font-weight:bold;letter-spacing:7px;color:#0d47a1;">${safeCode}</td>
                </tr>
              </table>
              <p style="margin:14px 0 26px;font-size:13px;font-weight:bold;color:#0d47a1;">Valido per 10 minuti</p>
              <p style="margin:0;padding-top:20px;border-top:1px solid #e4e9f1;font-size:12px;line-height:1.65;color:#67758a;">Se non hai richiesto la registrazione, puoi ignorare questa email.</p>
              <p style="margin:18px 0 0;font-size:12px;color:#718096;">Il team Ainapp</p>
            </td>
          </tr>
        </table>
        <!--[if mso]></td></tr></table><![endif]-->
      </td>
    </tr>
  </table>
</body>
</html>`;

  return {
    subject, text, html,
    attachments: [{
      filename: "ainapp_logo.png",
      path: path.join(__dirname, "ainapp_logo.png"),
      contentType: "image/png",
      contentDisposition: "inline",
      cid: LOGO_CID,
    }],
  };
}

module.exports = { buildRegistrationEmail };
