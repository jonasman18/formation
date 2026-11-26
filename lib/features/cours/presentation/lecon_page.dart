import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/utils/errors.dart';
import '../../gamification/data/gamification_service.dart';
import '../domain/cours.dart';
import 'cours_providers.dart';
import 'lecon_media.dart';

class LeconPage extends ConsumerStatefulWidget {
  const LeconPage({
    super.key,
    required this.formationId,
    required this.leconId,
  });

  final String formationId;
  final String leconId;

  @override
  ConsumerState<LeconPage> createState() => _LeconPageState();
}

class _LeconPageState extends ConsumerState<LeconPage> {
  bool _busy = false;

  Lecon? _trouver(List<Module> modules) {
    for (final m in modules) {
      for (final l in m.lecons) {
        if (l.id == widget.leconId) return l;
      }
    }
    return null;
  }

  Future<void> _terminer() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(coursRepositoryProvider).marquerTerminee(widget.leconId);
      ref.invalidate(leconsTermineesProvider);
      await ref.read(leconsTermineesProvider.future);
      ref.invalidate(mesPointsProvider);
      messenger.showSnackBar(
        const SnackBar(content: Text('Leçon terminée : +10 points 🎉')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final modules = ref.watch(modulesProvider(widget.formationId));
    final terminees = ref.watch(leconsTermineesProvider);
    final theme = Theme.of(context);

    // Nécessaire en dehors du contenu : le bouton du bas en dépend.
    final items = modules.asData?.value;
    final lecon = items == null ? null : _trouver(items);
    final terminee =
        lecon != null && (terminees.asData?.value.contains(lecon.id) ?? false);

    return PageAsync<List<Module>>(
      titre: 'Leçon',
      value: modules,
      onRetry: () => ref.invalidate(modulesProvider(widget.formationId)),
      fab: (lecon == null || terminee)
          ? null
          : FloatingActionButton.extended(
              onPressed: _busy ? null : _terminer,
              icon: _busy
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.check),
              label: Text(_busy ? 'Enregistrement…' : 'Marquer comme terminée'),
            ),
      enfants: (modulesData) {
        final l = _trouver(modulesData);
        if (l == null) {
          return const [
            SizedBox(height: 80),
            EtatVide(icone: Icons.search_off, message: 'Leçon introuvable.'),
          ];
        }

        return [
          Text(l.titre, style: theme.textTheme.headlineSmall),
          if (terminee) ...[
            const SizedBox(height: Esp.s),
            const Align(
              alignment: Alignment.centerLeft,
              child: Pastille(
                'Leçon terminée',
                ton: Ton.succes,
                icone: Icons.check_circle,
              ),
            ),
          ],
          const SizedBox(height: Esp.l),
          if (l.aTexte)
            CarteSection(
              enfants: [Text(l.contenu!, style: theme.textTheme.bodyLarge)],
            ),
          for (final v in l.videos)
            CarteSection(
              titre: v.nom,
              icone: Icons.play_circle_outline,
              enfants: [VideoLecon(key: ValueKey(v.id), chemin: v.url)],
            ),
          if (l.pdfs.isNotEmpty)
            CarteSection(
              titre: 'Documents',
              icone: Icons.picture_as_pdf_outlined,
              enfants: [
                for (final p in l.pdfs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Esp.s),
                    child: PdfLecon(chemin: p.url, nom: p.nom),
                  ),
              ],
            ),
          if (!l.aTexte && l.ressources.isEmpty)
            const EtatVide(
              icone: Icons.hourglass_empty,
              message: 'Aucun contenu pour le moment.',
            ),
          const SizedBox(height: 80), // laisse la place au bouton flottant
        ];
      },
    );
  }
}