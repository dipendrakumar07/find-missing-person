import 'package:flutter/material.dart';
import '../models/missing_person.dart';
import '../screens/person_detail_screen.dart';
import 'glass_card.dart';
import 'missing_poster_dialog.dart';

class AmberAlertBanner extends StatelessWidget {
  final MissingPerson person;

  const AmberAlertBanner({super.key, required this.person});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      margin: const EdgeInsets.only(bottom: 12),
      borderRadius: 20,
      padding: const EdgeInsets.all(14),
      borderColor: Colors.white.withValues(alpha: 0.35),
      gradient: LinearGradient(
        colors: [
          const Color(0xFFDC2626).withValues(alpha: 0.92),
          const Color(0xFF991B1B).withValues(alpha: 0.94),
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PersonDetailScreen(personId: person.id),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GlassPill(
                backgroundColor: Colors.white.withValues(alpha: 0.95),
                borderColor: Colors.white,
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.warning_amber_rounded, size: 13, color: Color(0xFFDC2626)),
                    SizedBox(width: 4),
                    Text(
                      'ACTIVE AMBER ALERT',
                      style: TextStyle(
                        color: Color(0xFFDC2626),
                        fontWeight: FontWeight.w900,
                        fontSize: 10,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              GlassPill(
                backgroundColor: Colors.white.withValues(alpha: 0.16),
                borderColor: Colors.white.withValues(alpha: 0.32),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: const Text(
                  'URGENT',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${person.fullName}, ${person.age} Yrs (${person.gender})',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              const Icon(Icons.location_on_rounded, size: 14, color: Color(0xFFFECACA)),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  'Missing from: ${person.lastSeenLocation}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFFFEE2E2),
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 11),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => PersonDetailScreen(personId: person.id),
                    ),
                  );
                },
                icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                label: const Text('View Case'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: const Color(0xFFDC2626),
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                  textStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                  shape: const StadiumBorder(),
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                onPressed: () => MissingPosterDialog.show(context, person),
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 15),
                label: const Text('Get Poster'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  backgroundColor: Colors.white.withValues(alpha: 0.14),
                  side: BorderSide(color: Colors.white.withValues(alpha: 0.55)),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
                  shape: const StadiumBorder(),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

