import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/learner_shell.dart';
import '../domain/formation.dart';
import 'catalogue_providers.dart';

class CataloguePage extends ConsumerStatefulWidget {
  const CataloguePage({super.key});

  @override
  ConsumerState<CataloguePage> createState() => _CataloguePageState();
}

class _CataloguePageState extends ConsumerState<CataloguePage> {
  final _recherche = TextEditingController();
  String _requete = '';

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  List<Formation> _filtrer(List<Formation> items) {
    final q = normaliser(_requete.trim());
    if (q.isEmpty) return items;
    return items.where((f) {
      final texte = normaliser(
        '${f.titre} ${f.description ?? ''} ${f.categorie ?? ''}',
      );
      return texte.contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PageAsync<List<Formation>>(
      titre: 'Catalogue',
      leading: const MenuButton(),
      largeurMax: 960,
      haut: BarreRecherche(
        controller: _recherche,
        hint: 'Rechercher une formation…',
        onChanged: (v) => setState(() => _requete = v),
      ),
      value: ref.watch(formationsPublieesProvider),
      onRetry: () => ref.invalidate(formationsPublieesProvider),
      onRefresh: () async {
        ref.invalidate(formationsPublieesProvider);
        await ref.read(formationsPublieesProvider.future);
      },
      enfants: (tous) {
        final items = _filtrer(tous);
        if (items.isEmpty) {
          return [
            const SizedBox(height: 80),
            EtatVide(
              icone: tous.isEmpty ? Icons.school_outlined : Icons.search_off,
              message: tous.isEmpty
                  ? 'Aucune formation disponible pour le moment.'
                  : 'Aucun résultat pour « ${_requete.trim()} ».',
            ),
          ];
        }
        return [
          GrilleCartes(
            enfants: [
              for (final f in items)
                CarteTap(
                  icone: iconeCategorie(f.categorie),
                  onTap: () => context.go('/catalogue/formation/${f.id}'),
                  enfants: [
                    if (f.categorie != null) ...[
                      Pastille(f.categorie!, ton: Ton.info),
                      const SizedBox(height: Esp.s),
                    ],
                    Text(f.titre, style: theme.textTheme.titleMedium),
                    if (f.description != null) ...[
                      const SizedBox(height: Esp.xs),
                      Text(
                        f.description!,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
            ],
          ),
        ];
      },
    );
  }
}