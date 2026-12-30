import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../app/app_colors.dart';
import '../../services/registration/registration_service.dart';
import '../common/oneapp_top_header.dart';

Future<bool> showRegistrationUnlockDialog(
  BuildContext context, {
  bool milestone = false,
  bool asPage = false,
}) async {
  if (!RegistrationService.enabled) return false;
  final service = RegistrationService.instance;
  await service.load();
  if (service.isRegistered) return true;
  if (!context.mounted) return false;
  if (asPage) {
    return await Navigator.of(context).push<bool>(MaterialPageRoute(
          builder: (_) =>
              _RegistrationUnlockDialog(milestone: milestone, asPage: true),
        )) ==
        true;
  }
  return await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _RegistrationUnlockDialog(milestone: milestone),
      ) ==
      true;
}

Future<void> showThreeMonthMilestoneDialog(BuildContext context) async {
  if (!RegistrationService.enabled) return;
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('3 mesi con Ainapp'),
      content: const Text(
        'Ricorda di eseguire regolarmente il backup o la sincronizzazione dei tuoi dati.',
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Continua'),
        ),
      ],
    ),
  );
}

class _RegistrationUnlockDialog extends StatefulWidget {
  const _RegistrationUnlockDialog(
      {required this.milestone, this.asPage = false});
  final bool asPage;
  final bool milestone;

  @override
  State<_RegistrationUnlockDialog> createState() =>
      _RegistrationUnlockDialogState();
}

class _RegistrationUnlockDialogState extends State<_RegistrationUnlockDialog> {
  final _service = RegistrationService.instance;
  final _formKey = GlobalKey<FormState>();
  final _nomeCtrl = TextEditingController();
  final _cognomeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  bool _accepted = false;
  bool _codeSent = false;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nomeCtrl.text = _service.nome;
    _cognomeCtrl.text = _service.cognome;
    _emailCtrl.text = _service.email;
    _codeSent = _service.hasPendingChallenge;
    _accepted = _codeSent;
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _cognomeCtrl.dispose();
    _emailCtrl.dispose();
    _codeCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_loading || !_formKey.currentState!.validate()) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _service.requestVerificationCode(
        nome: _nomeCtrl.text,
        cognome: _cognomeCtrl.text,
        email: _emailCtrl.text,
      );
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _codeCtrl.clear();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is RegistrationException
          ? e.message
          : 'Impossibile inviare il codice. Riprova.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _verify() async {
    if (_loading) return;
    if (!RegExp(r'^\d{5}$').hasMatch(_codeCtrl.text.trim())) {
      setState(
          () => _error = 'Inserisci il codice a 5 cifre ricevuto via email.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _service.verifyAndCompleteRegistration(_codeCtrl.text);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is RegistrationException
          ? e.message
          : 'Verifica non riuscita. Riprova.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _editData() => setState(() {
        _codeSent = false;
        _codeCtrl.clear();
        _error = null;
      });

  @override
  Widget build(BuildContext context) {
    final title = Text(
      !_accepted
          ? 'Registrati ad Ainapp'
          : (_codeSent ? 'Verifica la tua email' : 'Crea il tuo account'),
      style: const TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.bold,
        color: kAppPrimary,
      ),
    );
    final content = SingleChildScrollView(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_accepted) ...[
              Text(widget.milestone
                  ? 'Hai già completato 2 attività! Registrati per attivare il tuo account Ainapp.'
                  : 'Registrati per attivare il tuo account Ainapp.'),
              const SizedBox(height: 10),
              const Text(
                'La registrazione è facoltativa. Puoi continuare a utilizzare l’app e registrarti quando vuoi.',
              ),
            ] else ...[
              if (!_codeSent) ...[
                const Text(
                    'Inserisci i tuoi dati. Riceverai un codice di verifica via email. Il tuo account sarà attivo solo dopo la conferma del codice.'),
                const SizedBox(height: 10),
                const Text(
                    'Nome, cognome ed email saranno utilizzati per verificare e gestire la tua registrazione.'),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _nomeCtrl,
                  enabled: !_loading,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Nome',
                      border: OutlineInputBorder(),
                      isDense: true,
                      counterText: ''),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Inserisci il nome' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _cognomeCtrl,
                  enabled: !_loading,
                  maxLength: 80,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                      labelText: 'Cognome',
                      border: OutlineInputBorder(),
                      isDense: true,
                      counterText: ''),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? 'Inserisci il cognome' : null,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _emailCtrl,
                  enabled: !_loading,
                  maxLength: 254,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                      isDense: true,
                      counterText: ''),
                  validator: (v) {
                    final email = (v ?? '').trim();
                    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(email)
                        ? null
                        : 'Inserisci un indirizzo email valido';
                  },
                ),
              ] else ...[
                Text(
                    'Il codice a 5 cifre è stato inviato a ${_service.email}. Controlla anche la posta indesiderata. Il codice scade dopo 10 minuti.'),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _codeCtrl,
                  enabled: !_loading,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  maxLength: 5,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                      labelText: 'Codice di verifica',
                      border: OutlineInputBorder()),
                ),
                TextButton(
                  onPressed: _loading ? null : _sendCode,
                  child: const Text('Invia nuovamente il codice'),
                ),
                TextButton(
                  onPressed: _loading ? null : _editData,
                  child: const Text('Modifica indirizzo email'),
                ),
              ],
            ],
            if (_loading) const LinearProgressIndicator(),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: kAppDanger)),
            ],
          ],
        ),
      ),
    );
    final actions = <Widget>[
      TextButton(
        onPressed: _loading ? null : () => Navigator.of(context).pop(false),
        child: const Text('Più tardi'),
      ),
      FilledButton(
        onPressed: _loading
            ? null
            : (!_accepted
                ? () => setState(() => _accepted = true)
                : (_codeSent ? _verify : _sendCode)),
        child: Text(!_accepted
            ? 'Registrati'
            : (_codeSent ? 'Conferma codice' : 'Invia codice')),
      ),
    ];
    return PopScope(
      canPop: !_loading,
      child: widget.asPage
          ? Scaffold(
              appBar:
                  OneAppTopHeader(titleText: 'Account', showSettings: false),
              body: SafeArea(
                  child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      title,
                      const SizedBox(height: 12),
                      Expanded(child: content),
                      ...actions,
                    ]),
              )),
            )
          : AlertDialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18)),
              title: title,
              content: content,
              actions: actions,
            ),
    );
  }
}
