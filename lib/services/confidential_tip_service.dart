import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'auth_service.dart';

class ConfidentialTip {
  final String id;
  final String location;
  final String details;
  final String? photoNote;
  final DateTime createdAt;
  final String? reporterId;

  const ConfidentialTip({
    required this.id,
    required this.location,
    required this.details,
    this.photoNote,
    required this.createdAt,
    this.reporterId,
  });

  factory ConfidentialTip.fromMap(Map<String, dynamic> data, String id) {
    final ts = data['createdAt'];
    return ConfidentialTip(
      id: id,
      location: (data['location'] ?? '').toString(),
      details: (data['details'] ?? '').toString(),
      photoNote: data['photoNote']?.toString(),
      createdAt: ts is Timestamp ? ts.toDate() : DateTime.now(),
      reporterId: data['reporterId']?.toString(),
    );
  }
}

/// Private sighting tips — not shown on the public feed. Admin-only inbox.
class ConfidentialTipService extends ChangeNotifier {
  static final ConfidentialTipService _instance = ConfidentialTipService._internal();
  factory ConfidentialTipService() => _instance;
  ConfidentialTipService._internal();

  final CollectionReference _collection =
      FirebaseFirestore.instance.collection('confidential_tips');

  List<ConfidentialTip> _tips = [];
  List<ConfidentialTip> get tips => List.unmodifiable(_tips);

  Future<void> submit({
    required String location,
    required String details,
    String? photoNote,
  }) async {
    final payload = {
      'location': location.trim(),
      'details': details.trim(),
      'photoNote': photoNote?.trim(),
      'createdAt': FieldValue.serverTimestamp(),
      'reporterId': AuthService().userId,
      'status': 'new',
    };
    try {
      await _collection.add(payload);
    } catch (e) {
      debugPrint('Confidential tip local fallback: $e');
      _tips.insert(
        0,
        ConfidentialTip(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          location: location.trim(),
          details: details.trim(),
          photoNote: photoNote?.trim(),
          createdAt: DateTime.now(),
          reporterId: AuthService().userId,
        ),
      );
      notifyListeners();
    }
  }

  Future<void> loadForAdmin() async {
    if (!AuthService().isCurrentAdmin) {
      _tips = [];
      notifyListeners();
      return;
    }
    try {
      final snap = await _collection.orderBy('createdAt', descending: true).limit(100).get();
      _tips = snap.docs
          .map((d) => ConfidentialTip.fromMap(d.data() as Map<String, dynamic>, d.id))
          .toList();
      notifyListeners();
    } catch (e) {
      debugPrint('Confidential tips load notice: $e');
    }
  }
}
