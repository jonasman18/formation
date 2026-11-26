import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/supabase/supabase_providers.dart';
import '../../../shared/ui/ui.dart';
import '../../../shared/utils/errors.dart';
import '../../auth/presentation/auth_providers.dart';
import '../../inscriptions/presentation/demande_inscription.dart';
import '../../inscriptions/presentation/inscriptions_providers.dart';
import '../domain/formation.dart';
import 'catalogue_providers.dart';

/// Vrai si l'utilisateur est formateur ou administrateur (donc pas un apprenant).
final estPersonnelProvider = FutureProvider.autoDispose<bool>((ref) async {
  ref.watch(currentUserIdProvider);
  final client = ref.watch(supabaseClientProvider);
  final admin = await client.rpc('is_admin');
  if (admin == true) return true;
  final formateur = await client.rpc('is_formateur');
  return formateur == true;
});

/// Vrai si l'utilisateur peut gérer cette formation (propriétaire ou admin).
final peutGererProvider = FutureProvider.autoDispose.family<bool, String>((
  ref,
  formationId,
) async {
  ref.watch(currentUserIdProvider);
  final client = ref.watch(supabaseClientProvider);
  final r = await client.rpc(
    'peut_gerer',
    params: {'p_formation': formationId},
  );
  return r == true;
});

class FormationDetailPage extends ConsumerStatefulWidget {
  const FormationDetailPage({super.key, required this.formationId});
  final String formationId;

  @override
  ConsumerState<FormationDetailPage> createState() =>
      _FormationDetailPageState();
}

class _FormationDetailPageState extends ConsumerState<FormationDetailPage> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Données fraîches à chaque ouverture : une demande a pu être acceptée
    // entre-temps (les providers .family restent sinon en cache).
    Future.microtask(_rafraichir);
  }

  Future<void> _rafraichir() async {
    if (!mounted) return;
    final id = widget.formationId;
    ref.invalidate(inscritProvider(id));
    ref.invalidate(accesFormationProvider(id));
    ref.invalidate(maDemandeProvider(id));
  }

  Future<void> _sInscrire() async {
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      await ref.read(catalogueRepositoryProvider).sInscrire(widget.formationId);
      ref.invalidate(inscritProvider(widget.formationId));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// Bloc d'action pour un formateur ou un administrateur.
  Widget _blocPersonnel(WidgetRef ref, String id) {
    final peutGerer = ref.watch(peutGererProvider(id)).asData?.value ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Vous êtes connecté en tant que formateur ou administrateur : '
          'l’inscription est réservée aux apprenants.',
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: Esp.m),
        FilledButton.icon(
          onPressed: () => context.go('/catalogue/formation/$id/cours'),
          icon: const Icon(Icons.visibility_outlined),
          label: const Text('Voir le contenu'),
        ),
        if (peutGerer) ...[
          const SizedBox(height: Esp.s),
          OutlinedButton.icon(
            onPressed: () => context.go('/formateur/formation/$id'),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Gérer cette formation'),
          ),
        ],
      ],
    );
  }

  Widget _blocApprenant(WidgetRef ref, String id) {
    final inscrit = ref.watch(inscritProvider(id));
    final acces = ref.watch(accesFormationProvider(id));
    return inscrit.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => Text(humanError(e)),
      data: (dejaInscrit) {
        if (dejaInscrit) {
          return SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () => context.go('/catalogue/formation/$id/cours'),
              icon: const Icon(Icons.play_arrow),
              label: const Text('Accéder au cours'),
            ),
          );
        }
        return acces.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Text(humanError(e)),
          data: (mode) => mode == 'sur_demande'
              ? DemandeInscription(formationId: id)
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _busy ? null : _sInscrire,
                    child: const Text('S’inscrire à cette formation'),
                  ),
                ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.formationId;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return PageAsync<Formation>(
      titre: 'Formation',
      value: ref.watch(formationProvider(id)),
      onRetry: () => ref.invalidate(formationProvider(id)),
      onRefresh: _rafraichir,
      enfants: (f) => [
        Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: cs.primaryContainer,
              child: Icon(
                iconeCategorie(f.categorie),
                color: cs.onPrimaryContainer,
              ),
            ),
            const SizedBox(width: Esp.m),
            Expanded(
              child: Text(f.titre, style: theme.textTheme.headlineSmall),
            ),
          ],
        ),
        if (f.categorie != null) ...[
          const SizedBox(height: Esp.m),
          Align(
            alignment: Alignment.centerLeft,
            child: Pastille(f.categorie!, ton: Ton.info),
          ),
        ],
        const SizedBox(height: Esp.l),
        CarteSection(
          titre: 'Description',
          icone: Icons.info_outline,
          enfants: [Text(f.description ?? 'Aucune description.')],
        ),
        const SizedBox(height: Esp.s),
        Consumer(
          builder: (context, ref, _) => ref
              .watch(estPersonnelProvider)
              .when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Text(humanError(e)),
                data: (estPersonnel) => estPersonnel
                    ? _blocPersonnel(ref, id)
                    : _blocApprenant(ref, id),
              ),
        ),
      ],
    );
  }
}