import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'data.dart';
import 'voice.dart';

/// Optional Google sign-in, and two-way sync of entries through Firestore.
/// Each item is stored at users/{uid}/items/{key} as {v: json, t: version,
/// d: the session that wrote it}. The device copy is always the working copy.
class Sync extends ChangeNotifier {
  Sync._();
  static final Sync instance = Sync._();

  bool available = false, online = false, busy = false;
  String? message;
  User? _user;
  String _session = '';
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _listener;
  final Map<String, Timer> _pending = <String, Timer>{};
  final Set<String> _sending = <String>{};

  Store get _store => Store.instance;
  String? get email => _user?.email ?? _user?.displayName;
  int get waiting => _store.unsynced().length;

  Future<void> start() async {
    final raw = await rootBundle.loadString('assets/data/firebase.json');
    final config = jsonDecode(raw) as Map<String, dynamic>;
    String value(String key) => (config[key] as String? ?? '').trim();
    final appId = value(kIsWeb ? 'webAppId' : 'androidAppId');
    final project = value('projectId');
    if (value('apiKey').isEmpty || project.isEmpty || appId.isEmpty) return;
    try {
      await Firebase.initializeApp(
        options: FirebaseOptions(
          apiKey: value('apiKey'),
          appId: appId,
          messagingSenderId: value('messagingSenderId'),
          projectId: project,
          authDomain: '$project.firebaseapp.com',
        ),
      );
      // This app keeps its own offline copy, so Firestore should not.
      FirebaseFirestore.instance.settings =
          const Settings(persistenceEnabled: false);
      available = true;
      _store.onLocalChange = (key) => _schedule(key);
      FirebaseAuth.instance.authStateChanges().listen(_onUser);
      Timer.periodic(const Duration(seconds: 30), (_) => _pushAll().ignore());
    } catch (e) {
      debugPrint('Sync did not start: $e');
      message = 'Sync could not start. Check the connection and Firebase '
          'settings, then reopen the app.';
    }
    notifyListeners();
  }

  Future<void> signIn() async {
    busy = true;
    message = null;
    notifyListeners();
    try {
      final google = GoogleAuthProvider();
      google.setCustomParameters(
          <String, String>{'prompt': 'select_account'});
      if (kIsWeb) {
        await FirebaseAuth.instance.signInWithPopup(google);
      } else {
        await FirebaseAuth.instance.signInWithProvider(google);
      }
    } on FirebaseAuthException catch (e) {
      const cancelled = <String>{
        'popup-closed-by-user',
        'cancelled-popup-request',
        'web-context-canceled',
        'web-context-cancelled',
        'canceled',
      };
      if (!cancelled.contains(e.code)) {
        message = switch (e.code) {
          'unauthorized-domain' =>
            'Add this website to Authorized domains in Firebase.',
          'popup-blocked' => 'Allow pop-ups for this site, then try again.',
          'network-request-failed' => 'No connection. Please try again.',
          _ => 'Sign-in failed (${e.code}).',
        };
      }
    } catch (e) {
      message = 'Sign-in failed. Please try again.';
      debugPrint('Sign-in: $e');
    }
    busy = false;
    notifyListeners();
  }

  Future<void> signOut({required bool clear}) async {
    busy = true;
    message = null;
    notifyListeners();
    await _pushAll();
    if (clear && waiting > 0) {
      message = 'Some entries have not uploaded yet, so nothing was removed. '
          'Connect to the internet and try again.';
    } else {
      try {
        await FirebaseAuth.instance.signOut();
        if (clear) {
          await Voice.instance.deleteFiles(_store.recordings());
          await _store.wipe();
        }
      } catch (e) {
        message = 'Sign-out failed. Please try again.';
        debugPrint('Sign-out: $e');
      }
    }
    busy = false;
    notifyListeners();
  }

  Future<void> _onUser(User? user) async {
    await _listener?.cancel();
    _listener = null;
    for (final t in _pending.values) {
      t.cancel();
    }
    _pending.clear();
    online = false;
    _user = null;
    if (user == null) {
      notifyListeners();
      return;
    }
    final owner = _store.owner;
    if (owner != user.uid) {
      if (owner != null && _store.sharedKeys().isNotEmpty) {
        // Never mix one person's diary into another's account.
        await FirebaseAuth.instance.signOut();
        message = 'This device holds entries from another account. Sign in '
            'with that account, then sign out and choose Remove.';
        notifyListeners();
        return;
      }
      await _store.setOwner(user.uid);
    }
    final random = math.Random.secure();
    _session = '${random.nextInt(0x7fffffff)}-${random.nextInt(0x7fffffff)}';
    _user = user;
    _listener = _items(user)
        .snapshots(includeMetadataChanges: true)
        .listen(_onSnapshot, onError: (Object e) {
      online = false;
      message = 'Sync was refused. Check the Firestore rules in Firebase.';
      debugPrint('Sync: $e');
      notifyListeners();
    });
    notifyListeners();
  }

  CollectionReference<Map<String, dynamic>> _items(User user) =>
      FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('items');

  void _onSnapshot(QuerySnapshot<Map<String, dynamic>> snapshot) {
    for (final change in snapshot.docChanges) {
      final data = change.doc.data();
      if (change.type != DocumentChangeType.removed && data != null) {
        _receive(change.doc.id, data);
      }
    }
    final reached = !snapshot.metadata.isFromCache;
    if (reached && !online) {
      online = true;
      _pushAll().ignore();
    }
    online = reached;
    notifyListeners();
  }

  void _receive(String key, Map<String, dynamic> data) {
    final value = data['v'], version = data['t'];
    if (!Store.isShared(key) || value is! String || version is! num) return;
    final t = version.toInt();
    final synced = _store.syncedAt(key);
    if (t <= synced) return;
    if (data['d'] == _session) {
      _store.markSynced(key, t); // Our own upload coming back.
      return;
    }
    final at = _store.changedAt(key);
    if (!_store.has(key) || at <= synced) {
      _store.write(key, value, at: t, synced: t);
      return;
    }
    // Both sides changed since they last agreed.
    final mine = _store.payload(key);
    if (mine == value) {
      _store.write(key, value, at: t, synced: t);
      return;
    }
    final mineFirst = at < t || (at == t && mine.compareTo(value) < 0);
    final merged = mineFirst
        ? Store.merge(key, mine, value)
        : Store.merge(key, value, mine);
    _store.write(key, merged, at: math.max(at, t) + 1, synced: t);
    _schedule(key);
  }

  /// Waits for a pause in typing before uploading.
  void _schedule(String key) {
    if (_user == null) return;
    _pending[key]?.cancel();
    _pending[key] = Timer(const Duration(seconds: 2), () {
      _pending.remove(key);
      _push(key).ignore();
    });
  }

  Future<void> _pushAll() async {
    if (_user == null || !online) return;
    for (final key in _store.unsynced()) {
      if (!await _push(key)) return;
    }
  }

  /// Uploads one item, unless another device changed it first. False on error.
  Future<bool> _push(String key) async {
    final user = _user;
    if (user == null || !online) return false;
    if (_store.changedAt(key) <= _store.syncedAt(key)) return true;
    if (!_sending.add(key)) return true;
    final at = _store.changedAt(key);
    final synced = _store.syncedAt(key);
    final value = _store.payload(key);
    final ref = _items(user).doc(key);
    Map<String, dynamic>? newer;
    try {
      await FirebaseFirestore.instance.runTransaction<void>((tx) async {
        newer = null;
        final data = (await tx.get(ref)).data();
        final t = data?['t'];
        if (data != null &&
            t is num &&
            t.toInt() > synced &&
            data['d'] != _session) {
          newer = data;
          return;
        }
        tx.set(ref, <String, dynamic>{'v': value, 't': at, 'd': _session});
      }).timeout(const Duration(seconds: 20));
    } catch (e) {
      debugPrint('Upload $key: $e');
      return false;
    } finally {
      _sending.remove(key);
    }
    if (_user?.uid != user.uid) return false;
    final conflict = newer;
    if (conflict != null) {
      _receive(key, conflict);
    } else {
      _store.markSynced(key, math.max(at, _store.syncedAt(key)));
      if (_store.changedAt(key) > at) _schedule(key);
    }
    notifyListeners();
    return true;
  }
}
