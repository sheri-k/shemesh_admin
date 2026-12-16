import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:shemesh_admin/firebase_options.dart';

/// The Firestore databases the dashboard can show.
enum AppDatabase {
  production('production'),
  standard('(default)');

  const AppDatabase(this.databaseId);

  final String databaseId;
}

class FirebaseService {
  static const String tag = "FirebaseService";
  // Private constructor for singleton
  FirebaseService._internal();

  static final FirebaseService _instance = FirebaseService._internal();
  factory FirebaseService() => _instance;

  late final FirebaseApp app;

  /// The database every query reads from; changed by the dashboard toggle.
  AppDatabase selected = AppDatabase.production;

  Future<void>? _initFuture;

  /// Public access to Firestore, for the currently selected database.
  /// instanceFor() caches one instance per database, so this is cheap.
  FirebaseFirestore get firestore => FirebaseFirestore.instanceFor(
        app: app,
        databaseId: selected.databaseId,
      );

  Future<void> init() {
    _initFuture ??= _init();
    return _initFuture!;
  }

  Future<bool> _isAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user!.getIdTokenResult(true);
    return token.claims?['admin'] == true;
  }

  /// Initialize Firebase once
  Future<void> _init() async {
    app = await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}
