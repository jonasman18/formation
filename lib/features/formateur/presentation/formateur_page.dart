import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/learner_shell.dart';
import '../../inscriptions/presentation/inscriptions_providers.dart';
import '../domain/formation_geree.dart';
import 'formateur_providers.dart';

class FormateurPage extends ConsumerWidget {
  const FormateurPage({super.key});

  Ton _ton(String statut) => switch (statut) {
    'publie' => Ton.succes,
    'brouillon' => Ton.alerte,
    _ => Ton.neutre,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nbDemandes = ref.watch(demandesProvider).asData?.value.length ?? 0;
    final theme = Theme.of(context);

    return PageAsync<List<FormationGeree>>(
      titre: 'Espace formateur',
      leading: const MenuButton(),
      actions: [
        IconButton(
          tooltip: 'Demandes d\'inscription',
          icon: nbDemandes == 0
              ? const Icon(Icons.how_to_reg_outlined)
              : Badge(
                  label: Text('$nbDemandes'),
                  child: const Icon(Icons.how_to_reg_outlined),
                ),
          onPressed: () => context.go('/formateur/demandes'),
        ),
        IconButton(
          tooltip: 'Copies à corriger',
          icon: const Icon(Icons.rate_review_outlined),
          onPressed: () => context.go('/formateur/copies'),
        ),
      ],
      fab: FloatingActionButton.extended(
        onPressed: () => context.go('/formateur/formation/nouvelle'),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle formation'),
      ),
      value: ref.watch(formationsGereesProvider),
      onRetry: () => ref.invalidate(formationsGereesProvider),
      onRefresh: () async {
        ref.invalidate(formationsGereesProvider);
        await ref.read(formationsGereesProvider.future);
      },
      enfants: (items) {
        if (items.isEmpty) {
          return const [
            SizedBox(height: 80),
            EtatVide(
              icone: Icons.school_outlined,
              message:
                  'Vous n\'avez pas encore de formation.\nCréez la première avec le bouton ci-dessous.',
            ),
          ];
        }
        return [
          for (final f in items)
            CarteTap(
              onTap: () => context.go('/formateur/formation/${f.id}'),
              enfants: [
                Row(
                  children: [
                    Icon(
                      f.statut == 'publie' ? Icons.public : Icons.edit_note,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: Esp.m),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(f.titre, style: theme.textTheme.titleMedium),
                          const SizedBox(height: Esp.xs),
                          Pastille(libelleStatut(f.statut), ton: _ton(f.statut)),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Annonces',
                      icon: const Icon(Icons.campaign_outlined),
                      onPressed: () =>
                          context.go('/formateur/formation/${f.id}/annonces'),
                    ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ],
            ),
        ];
      },
    );
  }
}