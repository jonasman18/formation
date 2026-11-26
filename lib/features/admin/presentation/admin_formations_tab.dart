import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/utils/errors.dart';
import '../../../shared/widgets/async_body.dart';
import '../domain/admin_models.dart';
import '../domain/formation_admin.dart';
import 'admin_formations_providers.dart';
import 'admin_providers.dart';

/// Onglet « Formations » de l'administration : vue d'ensemble de toutes les
/// formations, avec leur responsable. L'administrateur supervise : il ouvre une
/// formation pour la modifier et peut changer le formateur responsable.
class FormationsAdminTab extends ConsumerWidget {
  const FormationsAdminTab({super.key});

  Future<void> _changerResponsable(
    BuildContext context,
    WidgetRef ref,
    FormationAdmin f,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final utilisateurs = await ref.read(utilisateursProvider.future);
    if (!context.mounted) return;

    final formateurs = utilisateurs
        .where((u) => u.role == 'formateur')
        .toList();
    if (formateurs.isEmpty) {
      messenger.showSnackBar(const SnackBar(content: Text('Aucun formateur.')));
      return;
    }

    final choisi = await showDialog<Utilisateur>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Responsable de « ${f.titre} »'),
        children: [
          for (final u in formateurs)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, u),
              child: Row(
                children: [
                  Expanded(
                    child: Text(u.nomComplet.isEmpty ? u.email : u.nomComplet),
                  ),
                  if (u.id == f.formateurId) const Icon(Icons.check, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
    if (choisi == null || choisi.id == f.formateurId) return;

    try {
      await ref
          .read(adminFormationsRepositoryProvider)
          .changerResponsable(f.id, choisi.id);
      ref.invalidate(formationsAdminProvider);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Nouveau responsable : '
            '${choisi.nomComplet.isEmpty ? choisi.email : choisi.nomComplet}',
          ),
        ),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    }
  }

  Ton _tonStatut(String libelle) {
    final n = normaliser(libelle);
    if (n.contains('publi')) return Ton.succes;
    if (n.contains('archiv')) return Ton.alerte;
    return Ton.neutre;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(formationsAdminProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: AsyncBody<List<FormationAdmin>>(
          value: liste,
          onRetry: () => ref.invalidate(formationsAdminProvider),
          data: (items) {
            if (items.isEmpty) {
              return const EtatVide(
                icone: Icons.school_outlined,
                message: 'Aucune formation.',
              );
            }
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(formationsAdminProvider);
                await ref.read(formationsAdminProvider.future);
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  Esp.page,
                  Esp.l,
                  Esp.page,
                  Esp.xl,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final f = items[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: Esp.m),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(
                        Esp.l,
                        Esp.s,
                        Esp.s,
                        Esp.s,
                      ),
                      onTap: () => context.push('/formateur/formation/${f.id}'),
                      leading: CircleAvatar(
                        backgroundColor: cs.primaryContainer,
                        foregroundColor: cs.onPrimaryContainer,
                        child: const Icon(Icons.school_outlined),
                      ),
                      title: Text(
                        f.titre,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium,
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: Esp.xs),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Responsable : '
                              '${f.formateurNom.isEmpty ? '—' : f.formateurNom}',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: Esp.s),
                            Wrap(
                              spacing: Esp.s,
                              runSpacing: Esp.xs,
                              children: [
                                Pastille(
                                  f.libelleStatut,
                                  ton: _tonStatut(f.libelleStatut),
                                ),
                                Pastille(
                                  '${f.nbInscrits} inscrit(s)',
                                  icone: Icons.people_outline,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Actions',
                        onSelected: (v) {
                          if (v == 'contenu') {
                            context.push('/admin/formation/${f.id}/contenu');
                          }
                          if (v == 'responsable') {
                            _changerResponsable(context, ref, f);
                          }
                        },
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: 'contenu',
                            child: Text('Voir le contenu'),
                          ),
                          PopupMenuItem(
                            value: 'responsable',
                            child: Text('Changer le responsable'),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}