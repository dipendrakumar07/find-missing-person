import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/missing_person.dart';

class CommunityAlert {
  final String id;
  final String type;
  final String personId;
  final String personName;
  final String photoUrl;
  final String location;
  final String message;
  final DateTime timestamp;

  CommunityAlert({
    required this.id,
    required this.type,
    required this.personId,
    required this.personName,
    required this.photoUrl,
    required this.location,
    required this.message,
    required this.timestamp,
  });

  factory CommunityAlert.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value) ?? DateTime.now();
      if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
      return DateTime.now();
    }

    return CommunityAlert(
      id: docId,
      type: map['type'] ?? 'FOUND_REUNITED',
      personId: map['personId'] ?? '',
      personName: map['personName'] ?? 'Missing Person',
      photoUrl: map['photoUrl'] ?? '',
      location: map['location'] ?? '',
      message: map['message'] ?? 'Person has been safely found and reunited!',
      timestamp: parseDate(map['foundTime'] ?? map['timestamp']),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'type': type,
      'personId': personId,
      'personName': personName,
      'photoUrl': photoUrl,
      'location': location,
      'message': message,
      'foundTime': Timestamp.fromDate(timestamp),
      'timestamp': FieldValue.serverTimestamp(),
    };
  }
}

class CommunityAlertService extends ChangeNotifier {
  static final CommunityAlertService _instance = CommunityAlertService._internal();
  factory CommunityAlertService() => _instance;
  CommunityAlertService._internal() {
    _initAlertsListener();
  }

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final List<CommunityAlert> _cachedAlerts = [];
  StreamSubscription? _sub;

  List<CommunityAlert> get activeAlerts => List.unmodifiable(_cachedAlerts);

  void _initAlertsListener() {
    try {
      _sub = _firestore
          .collection('community_alerts')
          .orderBy('timestamp', descending: true)
          .limit(10)
          .snapshots()
          .listen(
        (snapshot) {
          _cachedAlerts.clear();
          for (final doc in snapshot.docs) {
            _cachedAlerts.add(CommunityAlert.fromMap(doc.data(), doc.id));
          }
          notifyListeners();
        },
        onError: (e) {
          debugPrint('Community alerts listener fallback: $e');
        },
      );
    } catch (_) {}
  }

  /// Broadcasts an alert to all app users when someone is found and reunited
  Future<void> broadcastFoundAlert(MissingPerson person) async {
    final alert = CommunityAlert(
      id: 'found_${person.id}',
      type: 'FOUND_REUNITED',
      personId: person.id,
      personName: person.fullName,
      photoUrl: person.photoUrl ?? '',
      location: person.lastSeenLocation,
      message: '🎉 Great News! ${person.fullName} has been safely located and reunited with their family!',
      timestamp: DateTime.now(),
    );

    // 1. Immediately cache locally
    _cachedAlerts.removeWhere((a) => a.personId == person.id);
    _cachedAlerts.insert(0, alert);
    notifyListeners();

    // 2. Publish to Cloud Firestore so all devices receive the broadcast
    try {
      await _firestore
          .collection('community_alerts')
          .doc(alert.id)
          .set(alert.toMap(), SetOptions(merge: true))
          .timeout(const Duration(seconds: 5));
    } catch (e) {
      debugPrint('Notice broadcasting alert to cloud: $e');
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
