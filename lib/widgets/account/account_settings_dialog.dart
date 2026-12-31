import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../../screens/settings/main_menu.dart';
import '../../services/registration/registration_service.dart';
import '../common/oneapp_top_header.dart';

Future<bool> showAccountSettingsDialog(BuildContext context) =>
    showAccountSettingsPage(context);

Future<bool> showAccountSettingsPage(BuildContext context) async =>
    await Navigator.of(context).push<bool>(MaterialPageRoute(
      builder: (_) => const AccountSettingsPage(),
    )) ==
    true;

enum _AccountMode { register, signIn, verify, profile, reset }

/// Opened explicitly from Settings. Nothing on the dashboard depends on this
/// page or on a successful connection to Firebase.
class AccountSettingsPage extends StatefulWidget {
  final RegistrationService? service;
  const AccountSettingsPage({super.key, this.service});

  @override
  State<AccountSettingsPage> createState() => _AccountSettingsPageState();
}

class _AccountSettingsPageState extends State<AccountSettingsPage> {
  late final RegistrationService _service =
      widget.service ?? RegistrationService.instance;
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _surname = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _repeat = TextEditingController();
  _AccountMode _mode = _AccountMode.register;
  bool _loading = true, _ready = false, _busy = false, _accepted = false;
  bool _hidePassword = true, _hideRepeat = true, _verificationSent = false;
  String? _error, _notice;
  AccountProfile? _profile;

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  @override
  void dispose() {
    for (final controller in [_name, _surname, _email, _password, _repeat]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _syncProfile() {
    final previousUid = _profile?.uid;
    _profile = _service.profile;
    if (previousUid != null && previousUid != _profile?.uid) {
      _verificationSent = false;
    }
    final user = _profile;
    if (user != null) {
      _mode = user.verified ? _AccountMode.profile : _AccountMode.verify;
      _email.text = user.email;
      _password.clear();
      _repeat.clear();
    } else if (_mode == _AccountMode.profile || _mode == _AccountMode.verify) {
      _mode = _AccountMode.signIn;
      _password.clear();
      _repeat.clear();
    }
  }

  Future<void> _initialize() async {
    setState(() {
      _loading = true;
      _ready = false;
      _error = null;
    });
    try {
      await _service.load();
      if (!mounted) return;
      setState(() {
        _ready = true;
        _syncProfile();
      });
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _message(Object e) => e is RegistrationException
      ? e.message
      : 'Operazione non riuscita. Riprova più tardi. Ainapp resta utilizzabile offline.';

  void _go(_AccountMode mode) {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _mode = mode;
      _error = null;
      _notice = null;
      _password.clear();
      _repeat.clear();
      _hidePassword = true;
      _hideRepeat = true;
    });
  }

  Future<void> _run(
    Future<void> Function() work, {
    String? notice,
    bool sync = true,
  }) async {
    if (_busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      await work();
      if (mounted) setState(() => _notice = notice);
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) {
        setState(() {
          if (sync) _syncProfile();
          _busy = false;
        });
      }
    }
  }

  Future<void> _register() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    if (!_accepted) {
      setState(() => _error = 'Leggi e conferma l’informativa Privacy e dati.');
      return;
    }
    final name = _name.text, surname = _surname.text;
    final email = _email.text, password = _password.text;
    await _run(() async {
      await _service.create(
          nome: name, cognome: surname, email: email, password: password);
      // A failure here leaves the account pending, not incorrectly verified.
      await _service.sendVerification();
      if (mounted) _verificationSent = true;
    });
  }

  Future<void> _signIn() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final email = _email.text, password = _password.text;
    await _run(() => _service.signIn(email, password));
  }

  Future<void> _verify() async {
    await _run(() async {
      await _service.refresh();
      if (_service.profile == null) {
        throw const RegistrationException('Accedi nuovamente al tuo account.');
      }
      if (!_service.isRegistered) {
        throw const RegistrationException(
          'L’indirizzo non risulta ancora verificato. Apri il link ricevuto e riprova.',
        );
      }
    }, notice: 'Email verificata. Il tuo account è attivo.');
  }

  Future<void> _resend() async {
    await _run(() async {
      await _service.sendVerification();
      if (mounted) _verificationSent = true;
    }, notice: 'Link inviato. Controlla la tua posta.');
  }

  Future<void> _reset() async {
    if (_busy || !(_form.currentState?.validate() ?? false)) return;
    final email = _email.text;
    await _run(
      () => _service.resetPassword(email),
      sync: false,
      notice:
          'Se l’indirizzo è associato a un account, riceverai le istruzioni per reimpostare la password.',
    );
  }

  Future<void> _editName() async {
    final user = _profile;
    if (user == null || _busy) return;
    final result = await showDialog<_PromptResult>(
      context: context,
      builder: (_) => _AccountPrompt(
        title: 'Modifica profilo',
        detail: 'Aggiorna il nome visualizzato nel tuo account Firebase.',
        valueLabel: 'Nome e cognome',
        initialValue: user.name,
        action: 'Salva',
      ),
    );
    if (!mounted || result == null) return;
    await _run(() => _service.updateName(result.value),
        notice: 'Profilo aggiornato.');
  }

  Future<void> _editEmail() async {
    final user = _profile;
    if (user == null || _busy) return;
    final result = await showDialog<_PromptResult>(
      context: context,
      builder: (_) => const _AccountPrompt(
        title: 'Modifica email',
        detail:
            'Riceverai un link al nuovo indirizzo. L’email attuale rimane valida fino alla conferma.',
        valueLabel: 'Nuova email',
        requirePassword: true,
        email: true,
        action: 'Invia link',
      ),
    );
    if (!mounted || result == null) return;
    await _run(
      () => _service.changeEmail(result.value, result.password),
      notice:
          'Controlla la nuova email, conferma il link e torna qui. Premi Aggiorna stato account.',
    );
  }

  Future<void> _delete() async {
    if (_busy || _profile == null) return;
    final result = await showDialog<_PromptResult>(
      context: context,
      builder: (_) => const _AccountPrompt(
        title: 'Eliminare l’account?',
        detail:
            'Il tuo account Firebase verrà eliminato. Attività, liste e altri dati conservati sul telefono resteranno intatti. Digita la password per confermare.',
        requirePassword: true,
        action: 'Elimina account',
        danger: true,
      ),
    );
    if (!mounted || result == null) return;
    await _run(
      () => _service.delete(result.password),
      notice: 'Account eliminato. I tuoi dati locali sono rimasti intatti.',
    );
  }

  Future<void> _signOut() => _run(
        _service.signOut,
        notice: 'Accesso terminato. Puoi continuare a utilizzare Ainapp.',
      );

  bool get _anonymous => _profile == null;
  void _close() => Navigator.of(context).pop(_service.isRegistered);

  Widget _hero(IconData icon) => Align(
        alignment: Alignment.center,
        child: Container(
          margin: const EdgeInsets.only(bottom: 20),
          width: 82,
          height: 82,
          decoration: const BoxDecoration(
              color: kAppAccentSoft, shape: BoxShape.circle),
          child: Icon(icon, size: 40, color: kAppPrimary),
        ),
      );

  Widget _heading(String title, {bool center = false}) => Text(
        title,
        textAlign: center ? TextAlign.center : TextAlign.start,
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 24),
      );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool email = false,
    bool password = false,
    bool repeat = false,
    int? maxLength,
    String? Function(String?)? validate,
    Iterable<String>? autofill,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 13),
        child: TextFormField(
          controller: controller,
          key: ValueKey('account-$label'),
          enabled: !_busy,
          maxLength: maxLength,
          keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
          textCapitalization: !email && !password
              ? TextCapitalization.words
              : TextCapitalization.none,
          autocorrect: !email && !password,
          enableSuggestions: !password,
          obscureText: password && (repeat ? _hideRepeat : _hidePassword),
          autofillHints: autofill,
          validator: validate ??
              (v) => (v ?? '').trim().isEmpty ? 'Campo obbligatorio' : null,
          decoration: InputDecoration(
            labelText: label,
            counterText: '',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
            suffixIcon: password
                ? IconButton(
                    tooltip: 'Mostra o nascondi password',
                    onPressed: _busy
                        ? null
                        : () => setState(() {
                              if (repeat) {
                                _hideRepeat = !_hideRepeat;
                              } else {
                                _hidePassword = !_hidePassword;
                              }
                            }),
                    icon: Icon((repeat ? _hideRepeat : _hidePassword)
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                  )
                : null,
          ),
        ),
      );

  String? _emailValidator(String? value) =>
      RegistrationService.validEmail(value ?? '')
          ? null
          : 'Inserisci un indirizzo email valido';

  Widget _emailField() => _field(_email, 'Email',
      email: true,
      maxLength: 254,
      validate: _emailValidator,
      autofill: const [AutofillHints.email]);

  Widget _passwordField({bool registration = false}) => _field(
        _password,
        'Password',
        password: true,
        autofill: [
          registration ? AutofillHints.newPassword : AutofillHints.password
        ],
        validate: (v) {
          if ((v ?? '').isEmpty) return 'Inserisci la password';
          if (registration && v!.length < 6) return 'Minimo 6 caratteri';
          return null;
        },
      );

  Widget _messageBox(String text, {bool error = false}) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: error
              ? Theme.of(context).colorScheme.errorContainer
              : kAppAccentSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(text,
            style: TextStyle(
              color: error
                  ? Theme.of(context).colorScheme.onErrorContainer
                  : kAppPrimary,
              height: 1.4,
            )),
      );

  Widget _primary(String title, VoidCallback action) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child:
            FilledButton(onPressed: _busy ? null : action, child: Text(title)),
      );

  Widget _secondary(String title, VoidCallback action) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: OutlinedButton(
            onPressed: _busy ? null : action, child: Text(title)),
      );

  List<Widget> _registration() => [
        _heading('Crea il tuo account'),
        const SizedBox(height: 8),
        const Text(
            'La registrazione è facoltativa. Puoi utilizzare Ainapp anche senza un account.',
            style: TextStyle(height: 1.4)),
        const SizedBox(height: 22),
        _field(_name, 'Nome',
            maxLength: 80, autofill: const [AutofillHints.givenName]),
        _field(_surname, 'Cognome',
            maxLength: 80, autofill: const [AutofillHints.familyName]),
        _emailField(),
        _passwordField(registration: true),
        _field(_repeat, 'Ripeti password',
            password: true,
            repeat: true,
            validate: (v) => v == _password.text && (v ?? '').isNotEmpty
                ? null
                : 'Le password non coincidono'),
        const Text('Minimo 6 caratteri. Scegli una password lunga e unica.',
            style: TextStyle(fontSize: 12)),
        const SizedBox(height: 8),
        CheckboxListTile(
          value: _accepted,
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          onChanged:
              _busy ? null : (v) => setState(() => _accepted = v ?? false),
          title: const Text('Ho letto l’informativa Privacy e dati.'),
        ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: _busy
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const AinappPrivacyScreen())),
            child: const Text('Leggi Privacy e dati'),
          ),
        ),
        _primary('Registrati', _register),
        TextButton(
            onPressed: _busy ? null : () => _go(_AccountMode.signIn),
            child: const Text('Hai già un account? Accedi')),
      ];

  List<Widget> _signInForm() => [
        _hero(Icons.person_outline),
        _heading('Accedi ad Ainapp', center: true),
        const SizedBox(height: 18),
        _emailField(),
        _passwordField(),
        _primary('Accedi', _signIn),
        TextButton(
            onPressed: _busy ? null : () => _go(_AccountMode.reset),
            child: const Text('Password dimenticata?')),
        _secondary('Crea un account', () => _go(_AccountMode.register)),
      ];

  List<Widget> _verification() => [
        _hero(Icons.mail_outline),
        _heading('Verifica la tua email', center: true),
        const SizedBox(height: 12),
        Text(
            _verificationSent
                ? 'Abbiamo inviato un link di conferma a:'
                : 'Il tuo account è in attesa di conferma:',
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        Text(_profile?.email ?? '',
            textAlign: TextAlign.center,
            style: const TextStyle(
                fontWeight: FontWeight.w700, color: kAppPrimary)),
        const SizedBox(height: 20),
        _messageBox(
            '1. Apri l’email inviata da Ainapp.\n2. Tocca il link di conferma.\n3. Torna qui e verifica l’account.'),
        _primary('Ho confermato la mia email', _verify),
        _secondary(
            _verificationSent
                ? 'Invia nuovamente il link'
                : 'Invia link di verifica',
            _resend),
        const Text('Controlla anche la posta indesiderata.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
        TextButton(
            onPressed: _busy ? null : _signOut,
            child: const Text('Esci dall’account')),
        TextButton(
            onPressed: _busy ? null : _delete,
            child: const Text('Elimina account non confermato')),
      ];

  Widget _profileItem(
          IconData icon, String title, String subtitle, VoidCallback action,
          {bool danger = false}) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        enabled: !_busy,
        leading: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
              color: kAppAccentSoft, borderRadius: BorderRadius.circular(12)),
          child: Icon(icon, color: danger ? kAppDanger : kAppPrimary),
        ),
        title: Text(title,
            style: TextStyle(
                fontWeight: FontWeight.w600,
                color: danger ? kAppDanger : null)),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: _busy ? null : action,
      );

  List<Widget> _profileView() => [
        _hero(Icons.person_outline),
        _heading(
            _profile?.name.isNotEmpty == true
                ? _profile!.name
                : 'Account Ainapp',
            center: true),
        const SizedBox(height: 7),
        Text(_profile?.email ?? '', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.verified_outlined, color: Colors.green, size: 19),
          SizedBox(width: 5),
          Text('Email verificata',
              style:
                  TextStyle(color: Colors.green, fontWeight: FontWeight.bold)),
        ]),
        const SizedBox(height: 22),
        _profileItem(Icons.edit_outlined, 'Modifica profilo', 'Nome e cognome',
            _editName),
        const Divider(height: 1),
        _profileItem(Icons.mail_outline, 'Modifica email',
            'Conferma del nuovo indirizzo', _editEmail),
        const Divider(height: 1),
        _profileItem(
            Icons.refresh,
            'Aggiorna stato account',
            'Verifica email e profilo',
            () => _run(_service.refresh, notice: 'Stato account aggiornato.')),
        const Divider(height: 1),
        _profileItem(
            Icons.key_outlined,
            'Reimposta password',
            'Ricevi un link via email',
            () => _run(
                  () => _service.resetPassword(_profile!.email),
                  notice:
                      'Se la richiesta è valida, riceverai il link di recupero.',
                )),
        const Divider(height: 1),
        _profileItem(Icons.logout, 'Esci dall’account',
            'Le attività rimangono sul telefono', _signOut),
        const Divider(height: 1),
        _profileItem(Icons.delete_outline, 'Elimina account',
            'Con richiesta di conferma', _delete,
            danger: true),
        const SizedBox(height: 12),
        const Text('L’account non sincronizza le tue attività.',
            style: TextStyle(fontSize: 13)),
      ];

  List<Widget> _resetView() => [
        _hero(Icons.key_outlined),
        _heading('Recupera la password', center: true),
        const SizedBox(height: 12),
        const Text('Inserisci l’indirizzo email del tuo account Ainapp.',
            textAlign: TextAlign.center),
        const SizedBox(height: 20),
        _emailField(),
        _primary('Invia link di recupero', _reset),
        TextButton(
            onPressed: _busy ? null : () => _go(_AccountMode.signIn),
            child: const Text('Torna all’accesso')),
      ];

  @override
  Widget build(BuildContext context) {
    final title = switch (_mode) {
      _AccountMode.register => 'Registrazione',
      _AccountMode.signIn => 'Accesso',
      _AccountMode.verify => 'Verifica email',
      _AccountMode.profile => 'Account Ainapp',
      _AccountMode.reset => 'Recupero password',
    };
    return Scaffold(
      appBar: OneAppTopHeader(titleText: title, showSettings: false),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (_loading || _busy) const LinearProgressIndicator(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                children: [
                  if (_error != null) _messageBox(_error!, error: true),
                  if (_notice != null) _messageBox(_notice!),
                  if (!_loading && !_ready) _primary('Riprova', _initialize),
                  if (_ready)
                    AutofillGroup(
                      child: Form(
                        key: _form,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: switch (_mode) {
                            _AccountMode.register => _registration(),
                            _AccountMode.signIn => _signInForm(),
                            _AccountMode.verify => _verification(),
                            _AccountMode.profile => _profileView(),
                            _AccountMode.reset => _resetView(),
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (_anonymous || _mode == _AccountMode.verify)
              TextButton(
                  onPressed: _close,
                  child: const Text('Continua senza registrarti'))
            else
              TextButton(onPressed: _close, child: const Text('Chiudi')),
          ],
        ),
      ),
    );
  }
}

class _PromptResult {
  const _PromptResult(this.value, this.password);
  final String value, password;
}

class _AccountPrompt extends StatefulWidget {
  const _AccountPrompt({
    required this.title,
    required this.detail,
    required this.action,
    this.valueLabel,
    this.initialValue = '',
    this.requirePassword = false,
    this.email = false,
    this.danger = false,
  });
  final String title, detail, action, initialValue;
  final String? valueLabel;
  final bool requirePassword, email, danger;
  @override
  State<_AccountPrompt> createState() => _AccountPromptState();
}

class _AccountPromptState extends State<_AccountPrompt> {
  final _form = GlobalKey<FormState>();
  late final _value = TextEditingController(text: widget.initialValue);
  final _password = TextEditingController();
  bool _hidden = true;

  @override
  void dispose() {
    _value.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.title),
        content: SingleChildScrollView(
          child: Form(
            key: _form,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(widget.detail),
              const SizedBox(height: 16),
              if (widget.valueLabel != null)
                TextFormField(
                  controller: _value,
                  keyboardType: widget.email
                      ? TextInputType.emailAddress
                      : TextInputType.name,
                  maxLength: widget.email ? 254 : 161,
                  decoration: InputDecoration(
                    labelText: widget.valueLabel,
                    border: const OutlineInputBorder(),
                    counterText: '',
                  ),
                  validator: (v) => widget.email
                      ? (RegistrationService.validEmail(v ?? '')
                          ? null
                          : 'Email non valida')
                      : ((v ?? '').trim().isEmpty
                          ? 'Campo obbligatorio'
                          : null),
                ),
              if (widget.requirePassword) ...[
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: _hidden,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Password attuale',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _hidden = !_hidden),
                      icon: Icon(_hidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined),
                    ),
                  ),
                  validator: (v) =>
                      (v ?? '').isEmpty ? 'Inserisci la password' : null,
                ),
              ],
            ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Annulla')),
          FilledButton(
            style: widget.danger
                ? FilledButton.styleFrom(backgroundColor: kAppDanger)
                : null,
            onPressed: () {
              if (_form.currentState!.validate()) {
                Navigator.pop(
                    context, _PromptResult(_value.text, _password.text));
              }
            },
            child: Text(widget.action),
          ),
        ],
      );
}
