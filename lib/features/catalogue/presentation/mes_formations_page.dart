import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/widgets/learner_shell.dart';
import '../../certificats/data/certificats_service.dart';
import '../domain/formation.dart';
import 'catalogue_providers.dart';

class MesFormationsPage extends ConsumerStatefulWidget {
  const MesFormationsPage({super.key});

  @override
  ConsumerState<MesFormationsPage> createState() => _MesFormationsPageState();
}

class _MesFormationsPageState extends ConsumerState<MesFormationsPage> {
  /// Formation dont le certificat est en cours de génération.
  String? _busyId;

  final _recherche = TextEditingController();
  String _requete = '';

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  List<MaFormation> _filtrer(List<MaFormation> items) {
    final q = normaliser(_requete.trim());
    if (q.isEmpty) return items;
    return items.where((m) {
      final f = m.formation;
      final texte = normaliser(
        '${f.titre} ${f.description ?? ''} ${f.categorie ?? ''}',
      );
      return texte.contains(q);
    }).toList();
  }

  Future<void> _certificat(String formationId) async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busyId = formationId);
    try {
      final url = await ref
          .read(certificatsServiceProvider)
          .obtenirUrl(formationId);
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Impossible d’ouvrir le certificat.')),
        );
      }
    } on CertificatException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Erreur : $e')));
    } finally {
      if (mounted) setState(() => _busyId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PageAsync<List<MaFormation>>(
      titre: 'Mes formations',
      leading: const MenuButton(),
      largeurMax: 960,
      haut: BarreRecherche(
        controller: _recherche,
        hint: 'Rechercher dans mes formations…',
        onChanged: (v) => setState(() => _requete = v),
      ),
      value: ref.watch(mesFormationsProvider),
      onRetry: () => ref.invalidate(mesFormationsProvider),
      onRefresh: () async {
        ref.invalidate(mesFormationsProvider);
        await ref.read(mesFormationsProvider.future);
      },
      enfants: (tous) {
        final items = _filtrer(tous);
        if (items.isEmpty) {
          return [
            const SizedBox(height: 80),
            EtatVide(
              icone: tous.isEmpty ? Icons.school_outlined : Icons.search_off,
              message: tous.isEmpty
                  ? 'Vous n’êtes inscrit à aucune formation.'
                  : 'Aucun résultat pour « ${_requete.trim()} ».',
              bouton: tous.isEmpty
                  ? FilledButton.tonal(
                      onPressed: () => context.go('/catalogue'),
                      child: const Text('Explorer le catalogue'),
                    )
                  : null,
            ),
          ];
        }
        return [
          GrilleCartes(
            enfants: [
              for (final m in items)
                CarteTap(
                  icone: iconeCategorie(m.formation.categorie),
                  onTap: () => context.go(
                    '/catalogue/formation/${m.formation.id}/cours',
                  ),
                  enfants: [
                    Text(m.formation.titre, style: theme.textTheme.titleMedium),
                    const SizedBox(height: Esp.m),
                    BarreProgression(
                      pourcentage: m.pourcentage,
                      etiquette: '${m.pourcentage} % terminé',
                    ),
                    if (m.pourcentage >= 100) ...[
                      const SizedBox(height: Esp.m),
                      BoutonChargement(
                        icone: Icons.workspace_premium_outlined,
                        label: 'Obtenir mon certificat',
                        labelChargement: 'Génération…',
                        chargement: _busyId == m.formation.id,
                        onPressed: () => _certificat(m.formation.id),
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