import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../shared/ui/ui.dart';
import '../data/certificats_service.dart';

class CertificatItem {
  const CertificatItem({
    required this.formationId,
    required this.titre,
    required this.code,
    required this.delivreAt,
  });

  final String formationId;
  final String titre;
  final String code;
  final DateTime delivreAt;
}

final mesCertificatsProvider =
    FutureProvider.autoDispose<List<CertificatItem>>((ref) async {
      final client = ref.watch(supabaseClientProvider);
      final uid = client.auth.currentUser?.id;
      if (uid == null) return [];
      final rows = await client
          .from('certificats')
          .select('formation_id, code, delivre_at, formations(titre)')
          .eq('apprenant_id', uid)
          .order('delivre_at', ascending: false);
      return (rows as List).map((r) {
        final m = r as Map<String, dynamic>;
        final formation = m['formations'] as Map<String, dynamic>?;
        return CertificatItem(
          formationId: m['formation_id'] as String,
          titre: (formation?['titre'] as String?) ?? 'Formation',
          code: (m['code'] as String?) ?? '',
          delivreAt: DateTime.parse(m['delivre_at'] as String).toLocal(),
        );
      }).toList();
    });

class MesCertificatsPage extends ConsumerStatefulWidget {
  const MesCertificatsPage({super.key});

  @override
  ConsumerState<MesCertificatsPage> createState() => _MesCertificatsPageState();
}

class _MesCertificatsPageState extends ConsumerState<MesCertificatsPage> {
  String? _enCours;

  String _date(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  Future<void> _ouvrir(CertificatItem c, {bool forcer = false}) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _enCours = c.formationId);
    try {
      await ref
          .read(certificatsServiceProvider)
          .ouvrir(c.formationId, forcer: forcer);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Échec : $e')));
    } finally {
      if (mounted) setState(() => _enCours = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PageAsync<List<CertificatItem>>(
      titre: 'Mes certificats',
      value: ref.watch(mesCertificatsProvider),
      onRetry: () => ref.invalidate(mesCertificatsProvider),
      onRefresh: () async {
        ref.invalidate(mesCertificatsProvider);
        await ref.read(mesCertificatsProvider.future);
      },
      enfants: (liste) {
        if (liste.isEmpty) {
          return [
            const SizedBox(height: Esp.xl),
            Icon(
              Icons.workspace_premium_outlined,
              size: 56,
              color: theme.colorScheme.outline,
            ),
            const SizedBox(height: Esp.m),
            const Text(
              'Aucun certificat pour l\'instant.\n'
              'Terminez une formation à 100 % pour en obtenir un.',
              textAlign: TextAlign.center,
            ),
          ];
        }
        return [
          Text(
            'Appui long sur un certificat pour le télécharger à nouveau.',
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: Esp.m),
          for (final c in liste)
            Card(
              margin: const EdgeInsets.only(bottom: Esp.m),
              child: ListTile(
                leading: Icon(
                  Icons.workspace_premium_outlined,
                  color: theme.colorScheme.primary,
                ),
                title: Text(c.titre),
                subtitle: Text(
                  'Délivré le ${_date(c.delivreAt)}'
                  '${c.code.isEmpty ? '' : '\nCode : ${c.code}'}',
                ),
                isThreeLine: c.code.isNotEmpty,
                trailing: _enCours == c.formationId
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.picture_as_pdf_outlined),
                onTap: _enCours != null ? null : () => _ouvrir(c),
                onLongPress: _enCours != null
                    ? null
                    : () => _ouvrir(c, forcer: true),
              ),
            ),
        ];
      },
    );
  }
}