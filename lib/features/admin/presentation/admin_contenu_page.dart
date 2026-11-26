import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/ui.dart';
import '../../cours/domain/cours.dart';
import '../../cours/presentation/cours_providers.dart';
import '../../cours/presentation/ouvrir_ressource.dart';

class AdminContenuPage extends ConsumerWidget {
  const AdminContenuPage({super.key, required this.formationId});

  final String formationId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return PageAsync<List<Module>>(
      titre: 'Contenu de la formation',
      value: ref.watch(modulesProvider(formationId)),
      onRetry: () => ref.invalidate(modulesProvider(formationId)),
      onRefresh: () async {
        ref.invalidate(modulesProvider(formationId));
        await ref.read(modulesProvider(formationId).future);
      },
      enfants: (modules) {
        if (modules.isEmpty) {
          return [
            const SizedBox(height: 80),
            const EtatVide(
              icone: Icons.menu_book_outlined,
              message: 'Cette formation n\'a pas encore de module.',
            ),
          ];
        }
        return [
          for (final m in modules)
            _CarteModule(module: m, ouvert: modules.length == 1),
        ];
      },
    );
  }
}

/// Un module : titre, compteur de leçons, puis ses leçons.
class _CarteModule extends StatelessWidget {
  const _CarteModule({required this.module, required this.ouvert});

  final Module module;
  final bool ouvert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final nb = module.lecons.length;

    return Card(
      margin: const EdgeInsets.only(bottom: Esp.m),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: ouvert,
        shape: const Border(),
        collapsedShape: const Border(),
        title: Text(module.titre, style: theme.textTheme.titleMedium),
        subtitle: Text('$nb leçon(s)'),
        children: [
          if (module.lecons.isEmpty)
            const ListTile(dense: true, title: Text('Aucune leçon')),
          for (final l in module.lecons) _LeconAdmin(lecon: l),
        ],
      ),
    );
  }
}

class _LeconAdmin extends StatelessWidget {
  const _LeconAdmin({required this.lecon});

  final Lecon lecon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final nbVideos = lecon.ressources
        .where((r) => r.type == TypeLecon.video)
        .length;
    final nbPdfs = lecon.ressources.length - nbVideos;

    return ExpansionTile(
      shape: const Border(),
      collapsedShape: const Border(),
      leading: Icon(Icons.article_outlined, color: cs.primary),
      title: Text(lecon.titre),
      subtitle: Text('$nbVideos vidéo(s) · $nbPdfs PDF'),
      childrenPadding: const EdgeInsets.only(bottom: Esp.s),
      children: [
        if (lecon.aTexte)
          Padding(
            padding: const EdgeInsets.fromLTRB(Esp.l, 0, Esp.l, Esp.s),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(lecon.contenu!, style: theme.textTheme.bodyMedium),
            ),
          ),
        for (final r in lecon.ressources)
          ListTile(
            dense: true,
            leading: Icon(
              r.type == TypeLecon.video
                  ? Icons.play_circle_outline
                  : Icons.picture_as_pdf_outlined,
              color: cs.primary,
            ),
            title: Text(r.nom, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(r.type == TypeLecon.video ? 'Vidéo' : 'PDF'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => ouvrirRessource(context, r),
          ),
        if (!lecon.aTexte && lecon.ressources.isEmpty)
          const ListTile(dense: true, title: Text('Aucun contenu.')),
      ],
    );
  }
}