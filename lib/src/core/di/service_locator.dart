import 'package:cloud_firestore/cloud_firestore.dart';

/// Lazy service locator for Firebase singletons.
///
/// Currently unused by the mock flow (which is in-memory); kept so the real
/// Firestore backend can be wired in Step 4 without changing call sites.
class ServiceLocator {
  ServiceLocator._();

  static FirebaseFirestore? _firestore;

  /// Returns a shared Firestore instance.
  static FirebaseFirestore get firestore => _firestore ??= FirebaseFirestore.instance;
}
