import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/ui/ui.dart';
import '../../examen/presentation/examen_card.dart';
import '../domain/cours.dart';
import 'cours_providers.dart';

class CoursPage extends ConsumerWidget {
  const CoursPage({super.key, required this.formationId});
  final String formationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final terminees = ref.watch(leconsTermineesProvider);
    final base = '/catalogue/formation/$formationId/cours';

    return PageAsync<List<Module>>(
      titre: 'Cours',
      actions: [
        IconButton(
          tooltip: 'Annonces du formateur',
          icon: const Icon(Icons.campaign_outlined),
          onPressed: () => context.go('$base/annonces'),
        ),
      ],
      value: ref.watch(modulesProvider(formationId)),
      onRetry: () => ref.invalidate(modulesProvider(formationId)),
      onRefresh: () async {
        ref.invalidate(modulesProvider(formationId));
        ref.invalidate(leconsTermineesProvider);
        await ref.read(modulesProvider(formationId).future);
      },
      enfants: (items) {
        if (items.isEmpty) {
          return const [
            SizedBox(height: 80),
            EtatVide(
              icone: Icons.menu_book_outlined,
              message: 'Le contenu de ce cours sera bientôt disponible.',
            ),
          ];
        }

        final faites = terminees.asData?.value ?? <String>{};
        final toutes = [for (final m in items) ...m.lecons];
        final nbFaites = toutes.where((l) => faites.contains(l.id)).length;
        final pct =
            toutes.isEmpty ? 0 : (100 * nbFaites / toutes.length).round();

        return [
          ExamenCard(formationId: formationId),
          const SizedBox(height: Esp.m),
          CarteSection(
            titre: 'Progression',
            icone: Icons.trending_up,
            enfants: [
              BarreProgression(
                pourcentage: pct,
                etiquette:
                    '$pct % · $nbFaites / ${toutes.length} leçon(s) terminée(s)',
              ),
            ],
          ),
          for (final m in items)
            _CarteModule(module: m, faites: faites, base: base),
        ];
      },
    );
  }
}

/// Un module : titre, compteur de leçons, puis leçons, quiz et exercices.
class _CarteModule extends StatelessWidget {
  const _CarteModule({
    required this.module,
    required this.faites,
    required this.base,
  });

  final Module module;
  final Set<String> faites;
  final String base;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final total = module.lecons.length;
    final nb = module.lecons.where((l) => faites.contains(l.id)).length;

    return Card(
      margin: const EdgeInsets.only(bottom: Esp.m),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(module.titre, style: theme.textTheme.titleMedium),
        subtitle: total == 0 ? null : Text('$nb / $total leçon(s)'),
        children: [
          for (final l in module.lecons)
            ListTile(
              leading: Icon(
                faites.contains(l.id)
                    ? Icons.check_circle
                    : Icons.radio_button_unchecked,
                color: faites.contains(l.id) ? couleurSucces(context) : cs.outline,
              ),
              title: Text(l.titre),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('$base/lecon/${l.id}'),
            ),
          for (final q in module.quizzes)
            ListTile(
              leading: Icon(Icons.quiz_outlined, color: cs.primary),
              title: Text(q.titre),
              subtitle: const Text('Quiz'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('$base/quiz/${q.id}'),
            ),
          for (final x in module.exercices)
            ListTile(
              leading: Icon(Icons.edit_note, color: cs.primary),
              title: Text(x.titre),
              subtitle: const Text('Exercice'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.go('$base/exercice/${x.id}'),
            ),
        ],
      ),
    );
  }
}