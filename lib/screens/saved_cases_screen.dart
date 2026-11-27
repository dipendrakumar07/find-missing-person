import 'package:flutter/material.dart';
import '../services/missing_person_repository.dart';
import '../services/saved_cases_service.dart';
import '../widgets/social_post_card.dart';

class SavedCasesScreen extends StatelessWidget {
  const SavedCasesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F7FF),
      appBar: AppBar(
        title: const Text('Saved Cases', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([
          SavedCasesService(),
          MissingPersonRepository(),
        ]),
        builder: (context, _) {
          final savedIds = SavedCasesService().ids;
          final reports = MissingPersonRepository()
              .reports
              .where((r) => savedIds.contains(r.id))
              .toList();

          if (reports.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.bookmark_border_rounded, size: 56, color: Color(0xFF94A3B8)),
                    SizedBox(height: 12),
                    Text(
                      'No saved cases yet',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
                    ),
                    SizedBox(height: 6),
                    Text(
                      'Tap the bookmark on a community post to keep a private watchlist. This list is only on your device.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xFF64748B), height: 1.4),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(14),
            children: reports.map((p) => SocialPostCard(person: p)).toList(),
          );
        },
      ),
    );
  }
}
