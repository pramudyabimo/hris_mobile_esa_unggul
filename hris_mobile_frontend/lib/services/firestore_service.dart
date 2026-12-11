import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/dashboard_summary.dart';

abstract class HrisFirestoreService {
  bool get isAvailable;

  Stream<List<FollowUpItem>> watchFollowUps({String? employeeCode});

  Stream<List<FirestorePredictionRecord>> watchPredictions();

  Stream<List<NotificationItem>> watchNotifications();

  Stream<Map<String, dynamic>?> watchUserProfile(String docId);
}

class CloudFirestoreService implements HrisFirestoreService {
  CloudFirestoreService({bool? availableOverride})
      : _availableOverride = availableOverride;

  final bool? _availableOverride;

  @override
  bool get isAvailable => _availableOverride ?? Firebase.apps.isNotEmpty;

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  @override
  Stream<List<FollowUpItem>> watchFollowUps({String? employeeCode}) {
    if (!isAvailable) return const Stream.empty();
    Query<Map<String, dynamic>> query = _db.collection('retention_follow_ups');
    if (employeeCode != null && employeeCode.isNotEmpty) {
      query = query.where('employee_code', isEqualTo: employeeCode);
    }
    return query.snapshots().map((snapshot) {
      final items = snapshot.docs
          .map(
            (doc) => FollowUpItem.fromJson(
              doc.data(),
              source: 'Cloud Firestore',
            ),
          )
          .toList();
      items.sort((a, b) => b.id.compareTo(a.id));
      return items;
    });
  }

  @override
  Stream<List<FirestorePredictionRecord>> watchPredictions() {
    if (!isAvailable) return const Stream.empty();
    return _db.collection('turnover_predictions').snapshots().map((snapshot) {
      final items = snapshot.docs
          .map((doc) => FirestorePredictionRecord.fromMap(doc.data()))
          .toList();
      items.sort((a, b) => b.riskScore.compareTo(a.riskScore));
      return items;
    });
  }

  @override
  Stream<List<NotificationItem>> watchNotifications() {
    if (!isAvailable) return const Stream.empty();
    return _db.collection('notifications').snapshots().map((snapshot) {
      final items = snapshot.docs
          .map(
            (doc) => NotificationItem.fromJson(
              doc.data(),
              source: 'Cloud Firestore',
            ),
          )
          .toList();
      items.sort((a, b) => b.id.compareTo(a.id));
      return items;
    });
  }

  @override
  Stream<Map<String, dynamic>?> watchUserProfile(String docId) {
    if (!isAvailable || docId.isEmpty) return const Stream.empty();
    return _db
        .collection('users')
        .doc(docId)
        .snapshots()
        .map((doc) => doc.data());
  }
}
