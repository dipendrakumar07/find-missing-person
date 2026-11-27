import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/auth_service.dart';
import '../../services/confidential_tip_service.dart';

class ConfidentialTipsAdminScreen extends StatefulWidget {
  const ConfidentialTipsAdminScreen({super.key});

  @override
  State<ConfidentialTipsAdminScreen> createState() => _ConfidentialTipsAdminScreenState();
}

class _ConfidentialTipsAdminScreenState extends State<ConfidentialTipsAdminScreen> {
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await ConfidentialTipService().loadForAdmin();
    if (mounted) setState(() => _loading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (!AuthService().isCurrentAdmin) {
      return const Scaffold(
        body: Center(child: Text('Admin only')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Confidential tips', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListenableBuilder(
              listenable: ConfidentialTipService(),
              builder: (context, _) {
                final tips = ConfidentialTipService().tips;
                if (tips.isEmpty) {
                  return const Center(
                    child: Text('No confidential tips yet.'),
                  );
                }
                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: tips.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, i) {
                    final t = tips[i];
                    return Card(
                      child: ListTile(
                        title: Text(t.location, style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            '${t.details}\n${DateFormat('dd MMM yyyy, hh:mm a').format(t.createdAt)}',
                            style: const TextStyle(height: 1.4),
                          ),
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                );
              },
            ),
    );
  }
}
