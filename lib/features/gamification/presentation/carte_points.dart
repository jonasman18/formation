import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/ui/ui.dart';
import '../data/gamification_service.dart';

/// Carte de gamification affichée sur le profil de l'apprenant.
class CartePoints extends ConsumerWidget {
  const CartePoints({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final etat = ref.watch(mesPointsProvider);

    return etat.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(Esp.l),
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.error_outline),
          title: const Text('Impossible de charger vos points'),
          trailing: TextButton(
            onPressed: () => ref.invalidate(mesPointsProvider),
            child: const Text('Réessayer'),
          ),
        ),
      ),
      data: (p) {
        if (!p.apprenant) return const SizedBox.shrink();

        final formations = p.badges
            .where((b) => b.code == 'formation_terminee')
            .toList();
        final certifs = p.badges.where((b) => b.code == 'certifie').toList();

        return Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(Esp.l),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── Niveau, points, rang ──
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: cs.primaryContainer,
                      foregroundColor: cs.onPrimaryContainer,
                      child: Text('${p.niveau.numero}'),
                    ),
                    const SizedBox(width: Esp.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            p.niveau.nom,
                            style: theme.textTheme.titleMedium,
                          ),
                          Text(
                            '${p.points} points',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (p.rang != null)
                      Pastille(
                        '#${p.rang}',
                        ton: Ton.info,
                        icone: Icons.emoji_events_outlined,
                      ),
                  ],
                ),
                const SizedBox(height: Esp.m),
                BarreProgression(
                  pourcentage: (p.progression * 100).round(),
                  etiquette: p.restant == null
                      ? 'Niveau maximum atteint'
                      : 'Encore ${p.restant} pts pour le niveau suivant',
                ),
                const SizedBox(height: Esp.m),
                Divider(height: 1, color: cs.outlineVariant),

                // ── Formations terminées et certifications ──
                if (formations.isEmpty && certifs.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Esp.m),
                    child: Text(
                      'Terminez une formation pour gagner votre premier badge.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  )
                else ...[
                  if (formations.isNotEmpty)
                    _LigneBadge(
                      icone: Icons.flag_outlined,
                      titre: 'Formations terminées',
                      nombre: formations.length,
                      onTap: () => _voirListe(
                        context,
                        'Formations terminées',
                        Icons.flag_outlined,
                        formations,
                      ),
                    ),
                  if (formations.isNotEmpty && certifs.isNotEmpty)
                    Divider(height: 1, color: cs.outlineVariant),
                  if (certifs.isNotEmpty)
                    _LigneBadge(
                      icone: Icons.verified_outlined,
                      titre: 'Certifications',
                      nombre: certifs.length,
                      onTap: () => _voirListe(
                        context,
                        'Certifications',
                        Icons.verified_outlined,
                        certifs,
                      ),
                    ),
                ],

                Divider(height: 1, color: cs.outlineVariant),

                // ── Classement ──
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Apparaître dans le classement'),
                  value: p.visible,
                  onChanged: (v) async {
                    await definirClassementVisible(v);
                    ref.invalidate(mesPointsProvider);
                    ref.invalidate(classementProvider);
                  },
                ),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/profil/classement'),
                    icon: const Icon(Icons.leaderboard_outlined),
                    label: const Text('Voir le classement'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Ligne « icône, titre, nombre, chevron ».
class _LigneBadge extends StatelessWidget {
  const _LigneBadge({
    required this.icone,
    required this.titre,
    required this.nombre,
    required this.onTap,
  });

  final IconData icone;
  final String titre;
  final int nombre;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: Esp.m),
        child: Row(
          children: [
            Icon(icone, color: theme.colorScheme.primary),
            const SizedBox(width: Esp.m),
            Expanded(child: Text(titre, style: theme.textTheme.titleSmall)),
            Pastille('$nombre', ton: Ton.info),
            const SizedBox(width: Esp.xs),
            const Icon(Icons.chevron_right),
          ],
        ),
      ),
    );
  }
}

/// Fenêtre du bas : la liste des noms d'un groupe.
void _voirListe(
  BuildContext context,
  String titre,
  IconData icone,
  List<BadgeInfo> items,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      final theme = Theme.of(ctx);
      final cs = theme.colorScheme;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(ctx).height * 0.7,
          ),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(Esp.page, 0, Esp.page, Esp.l),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(Esp.s, 0, Esp.s, Esp.s),
                child: Text(
                  '$titre (${items.length})',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              for (final b in items)
                ListTile(
                  leading: CircleAvatar(
                    backgroundColor: cs.primaryContainer,
                    foregroundColor: cs.onPrimaryContainer,
                    child: Icon(icone),
                  ),
                  title: Text(b.description),
                ),
            ],
          ),
        ),
      );
    },
  );
}