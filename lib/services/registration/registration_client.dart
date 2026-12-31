import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import '../firebase/firebase_runtime.dart';

class RegistrationException implements Exception {
  const RegistrationException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// The SDK, never a SharedPreferences boolean, is the source of account state.
class AccountProfile {
  const AccountProfile({
    required this.uid,
    required this.email,
    required this.name,
    required this.verified,
  });

  final String uid, email, name;
  final bool verified;
}

/// Separates account screens from Firebase so the local flows can be tested
/// without registering real users or sending any email.
abstract class AccountClient {
  AccountProfile? get profile;
  Future<void> initialize();
  Future<void> create(String name, String email, String password);
  Future<void> signIn(String email, String password);
  Future<void> refresh();
  Future<void> sendVerification();
  Future<void> resetPassword(String email);
  Future<void> updateName(String name);
  Future<void> changeEmail(String email, String password);
  Future<void> signOut();
  Future<void> delete(String password);
}

String registrationErrorMessage(String code) {
  switch (code) {
    case 'network-request-failed':
      return 'Connessione non disponibile. Controlla Internet e riprova.';
    case 'too-many-requests':
    case 'quota-exceeded':
    case 'resource-exhausted':
      return 'Limite temporaneo del servizio raggiunto. Riprova più tardi. Ainapp resta utilizzabile senza account.';
    case 'invalid-email':
      return 'Inserisci un indirizzo email valido.';
    case 'weak-password':
      return 'La password non rispetta i requisiti. Scegline una più sicura.';
    case 'email-already-in-use':
      return 'Impossibile creare o modificare l’account. Se hai già un account, accedi o recupera la password.';
    case 'wrong-password':
    case 'user-not-found':
    case 'invalid-credential':
    case 'invalid-login-credentials':
    case 'user-disabled':
      return 'Accesso non riuscito. Controlla email e password o recupera la password.';
    case 'requires-recent-login':
      return 'Per sicurezza è necessario accedere nuovamente e riprovare.';
    case 'operation-not-allowed':
    case 'app-not-authorized':
    case 'invalid-api-key':
    case 'no-app':
      return 'Servizio account non disponibile. Puoi utilizzare Ainapp senza registrarti.';
    default:
      return 'Operazione non riuscita. Riprova più tardi. Le tue attività locali non sono state modificate.';
  }
}

class FirebaseRegistrationClient implements AccountClient {
  FirebaseAuth? _auth;

  @override
  AccountProfile? get profile {
    final user = _auth?.currentUser;
    if (user == null) return null;
    return AccountProfile(
      uid: user.uid,
      email: user.email ?? '',
      name: user.displayName ?? '',
      verified: user.emailVerified,
    );
  }

  Future<T> _run<T>(Future<T> Function(FirebaseAuth) operation) async {
    try {
      final auth = _auth ??= FirebaseAuth.instanceFor(
        app: await FirebaseRuntime.app(),
      );
      return await operation(auth);
    } on FirebaseAuthException catch (e) {
      throw RegistrationException(registrationErrorMessage(e.code));
    } on FirebaseException catch (e) {
      throw RegistrationException(registrationErrorMessage(e.code));
    } on RegistrationException {
      rethrow;
    } catch (_) {
      throw const RegistrationException(
        'Servizio account non disponibile. Puoi utilizzare Ainapp senza registrarti.',
      );
    }
  }

  User _user(FirebaseAuth auth) =>
      auth.currentUser ??
      (throw const RegistrationException('Accedi prima al tuo account.'));

  @override
  Future<void> initialize() => _run((_) async {});

  @override
  Future<void> create(String name, String email, String password) =>
      _run((auth) async {
        if (auth.currentUser != null) {
          throw const RegistrationException(
              'Esci dall’account prima di crearne un altro.');
        }
        final credential = await auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        final user = credential.user;
        if (user == null) {
          throw const RegistrationException(
              'Creazione account non confermata.');
        }
        // If this or the mail call fails, the created account remains pending.
        // Never repeat account creation as a side effect of resending email.
        await user.updateDisplayName(name);
      });

  @override
  Future<void> signIn(String email, String password) => _run((auth) async {
        await auth.signInWithEmailAndPassword(email: email, password: password);
      });

  @override
  Future<void> refresh() => _run((auth) async {
        final user = auth.currentUser;
        if (user == null) return;
        try {
          await user.reload();
        } on FirebaseAuthException catch (e) {
          if ([
            'user-disabled',
            'user-not-found',
            'user-token-expired',
            'invalid-user-token'
          ].contains(e.code)) {
            await auth.signOut();
          }
          rethrow;
        }
      });

  @override
  Future<void> sendVerification() => _run((auth) async {
        final user = _user(auth);
        if (user.emailVerified) return;
        await auth.setLanguageCode('it');
        // No action-code settings: use Firebase's built-in browser handler.
        await user.sendEmailVerification();
      });

  @override
  Future<void> resetPassword(String email) => _run((auth) async {
        await auth.setLanguageCode('it');
        try {
          await auth.sendPasswordResetEmail(email: email);
        } on FirebaseAuthException catch (e) {
          // Do not distinguish a missing account from a successful request.
          if (e.code != 'user-not-found') rethrow;
        }
      });

  @override
  Future<void> updateName(String name) =>
      _run((auth) => _user(auth).updateDisplayName(name));

  Future<User> _reauthenticate(FirebaseAuth auth, String password) async {
    final user = _user(auth);
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw const RegistrationException('Email account non disponibile.');
    }
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: email, password: password),
    );
    final recent = _user(auth);
    if (recent.uid != user.uid) {
      throw const RegistrationException(
          'L’account è cambiato. Accedi nuovamente.');
    }
    return recent;
  }

  @override
  Future<void> changeEmail(String email, String password) => _run((auth) async {
        final user = await _reauthenticate(auth, password);
        await auth.setLanguageCode('it');
        // Compatible with email enumeration protection; old email remains until
        // the owner clicks the verification link at the new email address.
        await user.verifyBeforeUpdateEmail(email);
      });

  @override
  Future<void> signOut() => _run((auth) => auth.signOut());

  @override
  Future<void> delete(String password) => _run((auth) async {
        final user = await _reauthenticate(auth, password);
        await user.delete();
      });
}
