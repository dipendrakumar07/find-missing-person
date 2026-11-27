import 'package:flutter/material.dart';
import 'emergency_helplines_screen.dart';

class SafetyTipsScreen extends StatelessWidget {
  const SafetyTipsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final tips = [
      (
        Icons.timer_rounded,
        'Golden hour',
        'Report a missing person as soon as it is safe to do so. Early photos and last-seen details help AI matching.',
      ),
      (
        Icons.photo_camera_rounded,
        'Clear recent photos',
        'Use a recent, well-lit face photo. Avoid group photos so face matching can work accurately.',
      ),
      (
        Icons.place_rounded,
        'Last seen, not guesses',
        'Share the last confirmed location and clothing. Do not post unverified rumours in comments.',
      ),
      (
        Icons.lock_rounded,
        'Protect the family',
        'Do not publicly post Aadhaar, home address, or full phone numbers. Use in-app contact instead.',
      ),
      (
        Icons.group_rounded,
        'Help without harm',
        'If you think you saw someone, report a sighting in the app. Do not confront a stranger or child alone.',
      ),
      (
        Icons.emergency_rounded,
        'Call 112 first in danger',
        'If someone is in immediate danger, call National Emergency 112. The app supports search — it does not replace police.',
      ),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FF),
      appBar: AppBar(
        title: const Text('Safety Tips', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: const LinearGradient(
                colors: [Color(0xFFDC2626), Color(0xFFEA580C)],
              ),
            ),
            child: const Text(
              'Help search safely. Protect the missing person and their family while you share alerts.',
              style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600, height: 1.4),
            ),
          ),
          const SizedBox(height: 14),
          ...tips.map(
            (t) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(t.$1, color: const Color(0xFF1D4ED8)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(t.$2, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
                        const SizedBox(height: 4),
                        Text(t.$3, style: const TextStyle(color: Color(0xFF475569), height: 1.4, fontSize: 13.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          ElevatedButton.icon(
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const EmergencyHelplinesScreen()),
              );
            },
            icon: const Icon(Icons.phone_in_talk_rounded),
            label: const Text('Open SOS Helplines'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
              foregroundColor: Colors.white,
              minimumSize: const Size.fromHeight(48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }
}
