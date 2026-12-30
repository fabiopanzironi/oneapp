import 'package:flutter/material.dart';
import '../../app/app_colors.dart';
import '../common/oneapp_top_header.dart';
import '../../services/registration/registration_service.dart';

Future<bool> showAccountSettingsDialog(BuildContext context) async {
  if (!RegistrationService.enabled) return false;
  final res = await showDialog<bool>(
    context: context,
    builder: (_) => const _AccountSettingsDialog(),
  );
  return res == true;
}

Future<bool> showAccountSettingsPage(BuildContext context) async {
  if (!RegistrationService.enabled) return false;
  return await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => const _AccountSettingsDialog(asPage: true),
      )) ==
      true;
}

class _AccountSettingsDialog extends StatefulWidget {
  final bool asPage;
  const _AccountSettingsDialog({this.asPage = false});

  @override
  State<_AccountSettingsDialog> createState() => _AccountSettingsDialogState();
}

class _AccountSettingsDialogState extends State<_AccountSettingsDialog> {
  final _nomeCtrl = TextEditingController();
  final _cognomeCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();

  bool _loading = true;
  bool _busy = false;
  bool _otpSent = false;
  int _cooldownSec = 0;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    _initProfile();
  }

  Future<void> _initProfile() async {
    final reg = RegistrationService.instance;
    await reg.load();
    if (!mounted) return;
    _nomeCtrl.text = reg.nome;
    _cognomeCtrl.text = reg.cognome;
    _emailCtrl.text = reg.email;
    setState(() {
      _loading = false;
      _otpSent = reg.hasPendingChallenge;
    });
  }

  @override
  void dispose() {
    _nomeCtrl.dispose();
    _cognomeCtrl.dispose();
    _emailCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  void _startCooldown() {
    setState(() => _cooldownSec = 30);
    Future.doWhile(() async {
      await Future.delayed(const Duration(seconds: 1));
      if (!mounted) return false;
      if (_cooldownSec <= 1) {
        setState(() => _cooldownSec = 0);
        return false;
      }
      setState(() => _cooldownSec--);
      return true;
    });
  }

  Future<void> _sendOrResendOtp() async {
    final nome = _nomeCtrl.text.trim();
    final cognome = _cognomeCtrl.text.trim();
    final email = _emailCtrl.text.trim().toLowerCase();

    if (nome.isEmpty || cognome.isEmpty) {
      setState(() => _error = 'Inserisci nome e cognome.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Inserisci una nuova email valida.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      final needsOtp = await RegistrationService.instance.beginEmailChange(
        nome: nome,
        cognome: cognome,
        newEmail: email,
      );
      if (!mounted) return;
      if (!needsOtp) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _otpSent = true;
        _info = 'Codice OTP inviato a $email.';
      });
      _startCooldown();
    } on RegistrationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Invio OTP non riuscito.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _verifyOtp() async {
    final code = _otpCtrl.text.trim();
    if (!RegExp(r'^\d{5}$').hasMatch(code)) {
      setState(() =>
          _error = 'Inserisci il codice OTP a 5 cifre ricevuto via email.');
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });

    try {
      await RegistrationService.instance.verifyEmailChange(code);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on RegistrationException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Verifica OTP non riuscita.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reg = RegistrationService.instance;

    const title = Row(
      children: [
        Icon(Icons.manage_accounts, color: kAppPrimary),
        SizedBox(width: 8),
        Text('Account Ainapp', style: TextStyle(fontWeight: FontWeight.bold)),
      ],
    );
    final content = _loading
        ? const SizedBox(
            height: 90,
            child: Center(child: CircularProgressIndicator(color: kAppPrimary)),
          )
        : SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE3F2FD),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    reg.isRegistered
                        ? 'Stato: Verificato • Email attuale: ${reg.email}'
                        : 'Stato: In attesa di verifica email',
                    style: const TextStyle(
                        fontSize: 12.5, fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nomeCtrl,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                      labelText: 'Nome', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _cognomeCtrl,
                  enabled: !_busy,
                  decoration: const InputDecoration(
                      labelText: 'Cognome', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _emailCtrl,
                  enabled: !_busy,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email account', border: OutlineInputBorder()),
                ),
                if (_otpSent) ...[
                  const SizedBox(height: 12),
                  TextField(
                    controller: _otpCtrl,
                    enabled: !_busy,
                    keyboardType: TextInputType.number,
                    maxLength: 5,
                    decoration: const InputDecoration(
                      labelText: 'Codice OTP (5 cifre)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
                if (_info != null) ...[
                  const SizedBox(height: 8),
                  Text(_info!,
                      style: const TextStyle(
                          color: Color(0xFF1565C0), fontSize: 12.5)),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Text(_error!,
                      style:
                          const TextStyle(color: kAppDanger, fontSize: 12.5)),
                ],
              ],
            ),
          );
    final actions = <Widget>[
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(false),
        child: const Text('Chiudi'),
      ),
      if (_otpSent)
        TextButton(
          onPressed: (_busy || _cooldownSec > 0) ? null : _sendOrResendOtp,
          child: Text(
              _cooldownSec > 0 ? 'Reinvia (${_cooldownSec}s)' : 'Reinvia OTP'),
        ),
      FilledButton(
        onPressed: _busy ? null : (_otpSent ? _verifyOtp : _sendOrResendOtp),
        child: Text(_otpSent ? 'Verifica OTP' : 'Salva / Invia OTP'),
      ),
    ];
    if (widget.asPage) {
      return Scaffold(
        appBar:
            const OneAppTopHeader(titleText: 'Account', showSettings: false),
        body: SafeArea(
            child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: content),
            ...actions.skip(1),
          ]),
        )),
      );
    }
    return AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: title,
      content: content,
      actions: actions,
    );
  }
}
