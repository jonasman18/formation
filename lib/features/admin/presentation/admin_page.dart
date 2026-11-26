import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/utils/errors.dart';
import '../../../shared/widgets/async_body.dart';
import '../../../shared/widgets/learner_shell.dart';
import '../domain/admin_models.dart';
import 'admin_formations_tab.dart';
import 'admin_providers.dart';
import 'admin_stats_tab.dart';

class AdminPage extends StatelessWidget {
  const AdminPage({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: FondDegrade(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          appBar: AppBar(
            leading: const MenuButton(),
            title: const Text('Administration'),
            bottom: const TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              tabs: [
                Tab(text: 'Statistiques'),
                Tab(text: 'Utilisateurs'),
                Tab(text: 'Formations'),
                Tab(text: 'Catégories'),
              ],
            ),
          ),
          body: const TabBarView(
            children: [
              StatistiquesAdminTab(),
              _UtilisateursTab(),
              FormationsAdminTab(),
              _CategoriesTab(),
            ],
          ),
        ),
      ),
    );
  }
}

/// Contenu centré, largeur limitée (tablette).
class _Centre extends StatelessWidget {
  const _Centre({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720),
        child: child,
      ),
    );
  }
}

// ======================= Utilisateurs =======================

class _UtilisateursTab extends ConsumerStatefulWidget {
  const _UtilisateursTab();

  @override
  ConsumerState<_UtilisateursTab> createState() => _UtilisateursTabState();
}

class _UtilisateursTabState extends ConsumerState<_UtilisateursTab> {
  final _champ = TextEditingController();
  String _recherche = '';
  String? _filtreRole; // null = tous

  @override
  void dispose() {
    _champ.dispose();
    super.dispose();
  }

  Future<void> _changerRole(Utilisateur u, String role) async {
    if (role == u.role) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Changer le rôle ?'),
        content: Text(
          '${u.nomComplet.isEmpty ? u.email : u.nomComplet} '
          'deviendra « ${libelleRole(role)} ».',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Confirmer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(adminRepositoryProvider);
    try {
      await repo.changerRole(u.id, role);
      ref.invalidate(utilisateursProvider);
      messenger.showSnackBar(
        SnackBar(content: Text('Rôle mis à jour : ${libelleRole(role)}')),
      );
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    }
  }

  Ton _tonRole(String role) => switch (role) {
    'admin' => Ton.alerte,
    'formateur' => Ton.info,
    _ => Ton.neutre,
  };

  Widget _filtre(String label, String? valeur) {
    return Padding(
      padding: const EdgeInsets.only(right: Esp.s),
      child: ChoiceChip(
        label: Text(label),
        selected: _filtreRole == valeur,
        showCheckmark: false,
        onSelected: (_) => setState(() => _filtreRole = valeur),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final monId = Supabase.instance.client.auth.currentUser?.id;
    final liste = ref.watch(utilisateursProvider);
    final cs = Theme.of(context).colorScheme;

    return _Centre(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Esp.page,
              Esp.m,
              Esp.page,
              Esp.s,
            ),
            child: BarreRecherche(
              controller: _champ,
              hint: 'Rechercher un utilisateur…',
              onChanged: (v) =>
                  setState(() => _recherche = normaliser(v.trim())),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: Esp.page),
              children: [
                _filtre('Tous', null),
                for (final r in rolesDisponibles) _filtre(libelleRole(r), r),
              ],
            ),
          ),
          Expanded(
            child: AsyncBody<List<Utilisateur>>(
              value: liste,
              onRetry: () => ref.invalidate(utilisateursProvider),
              data: (tous) {
                final items = tous.where((u) {
                  if (_filtreRole != null && u.role != _filtreRole) {
                    return false;
                  }
                  if (_recherche.isEmpty) return true;
                  return normaliser(u.email).contains(_recherche) ||
                      normaliser(u.texteRecherche).contains(_recherche);
                }).toList();

                if (items.isEmpty) {
                  return const EtatVide(
                    icone: Icons.person_search_outlined,
                    message: 'Aucun utilisateur.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async {
                    ref.invalidate(utilisateursProvider);
                    await ref.read(utilisateursProvider.future);
                  },
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.fromLTRB(
                      Esp.page,
                      Esp.s,
                      Esp.page,
                      Esp.xl,
                    ),
                    itemCount: items.length,
                    itemBuilder: (_, i) {
                      final u = items[i];
                      final moi = u.id == monId;
                      final pastille = Pastille(
                        libelleRole(u.role),
                        ton: _tonRole(u.role),
                      );
                      return Card(
                        margin: const EdgeInsets.only(bottom: Esp.s),
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: cs.primaryContainer,
                            foregroundColor: cs.onPrimaryContainer,
                            child: Text(u.initiales),
                          ),
                          title: Text(
                            u.nomComplet.isEmpty ? u.email : u.nomComplet,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${u.email}${moi ? ' · vous' : ''}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          // On ne peut pas se retirer soi-même le rôle admin.
                          trailing: moi
                              ? pastille
                              : PopupMenuButton<String>(
                                  tooltip: 'Changer le rôle',
                                  onSelected: (r) => _changerRole(u, r),
                                  itemBuilder: (_) => [
                                    for (final r in rolesDisponibles)
                                      CheckedPopupMenuItem<String>(
                                        value: r,
                                        checked: r == u.role,
                                        child: Text(libelleRole(r)),
                                      ),
                                  ],
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      pastille,
                                      const Icon(Icons.arrow_drop_down),
                                    ],
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// ======================= Catégories =======================

class _CategoriesTab extends ConsumerWidget {
  const _CategoriesTab();

  Future<String?> _saisirNom(BuildContext context, {String? initial}) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(initial == null ? 'Nouvelle catégorie' : 'Renommer'),
        content: TextField(
          controller: c,
          autofocus: true,
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(labelText: 'Nom'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              final v = c.text.trim();
              if (v.isEmpty) return;
              Navigator.pop(ctx, v);
            },
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
  }

  Future<void> _creer(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final nom = await _saisirNom(context);
    if (nom == null) return;
    try {
      await ref.read(adminRepositoryProvider).creerCategorie(nom);
      ref.invalidate(categoriesAdminProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    }
  }

  Future<void> _renommer(
    BuildContext context,
    WidgetRef ref,
    CategorieAdmin c,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final nom = await _saisirNom(context, initial: c.nom);
    if (nom == null || nom == c.nom) return;
    try {
      await ref.read(adminRepositoryProvider).renommerCategorie(c.id, nom);
      ref.invalidate(categoriesAdminProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    }
  }

  Future<void> _supprimer(
    BuildContext context,
    WidgetRef ref,
    CategorieAdmin c,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer « ${c.nom} » ?'),
        content: Text(
          c.nbFormations == 0
              ? 'Cette catégorie ne contient aucune formation.'
              : '${c.nbFormations} formation(s) seront conservées, '
                    'mais n\'auront plus de catégorie.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(adminRepositoryProvider).supprimerCategorie(c.id);
      ref.invalidate(categoriesAdminProvider);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liste = ref.watch(categoriesAdminProvider);
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _creer(context, ref),
        icon: const Icon(Icons.add),
        label: const Text('Nouvelle catégorie'),
      ),
      body: _Centre(
        child: AsyncBody<List<CategorieAdmin>>(
          value: liste,
          onRetry: () => ref.invalidate(categoriesAdminProvider),
          data: (items) {
            if (items.isEmpty) {
              return const EtatVide(
                icone: Icons.label_outline,
                message: 'Aucune catégorie.',
              );
            }
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(categoriesAdminProvider);
                await ref.read(categoriesAdminProvider.future);
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                  Esp.page,
                  Esp.l,
                  Esp.page,
                  88,
                ),
                itemCount: items.length,
                itemBuilder: (_, i) {
                  final c = items[i];
                  return Card(
                    margin: const EdgeInsets.only(bottom: Esp.s),
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: cs.primaryContainer,
                        foregroundColor: cs.onPrimaryContainer,
                        child: Icon(iconeCategorie(c.nom)),
                      ),
                      title: Text(c.nom),
                      subtitle: Text('${c.nbFormations} formation(s)'),
                      trailing: PopupMenuButton<String>(
                        tooltip: 'Actions',
                        icon: const Icon(Icons.more_vert),
                        onSelected: (a) {
                          if (a == 'renommer') _renommer(context, ref, c);
                          if (a == 'supprimer') _supprimer(context, ref, c);
                        },
                        itemBuilder: (ctx) => [
                          const PopupMenuItem(
                            value: 'renommer',
                            child: Text('Renommer'),
                          ),
                          PopupMenuItem(
                            value: 'supprimer',
                            child: Text(
                              'Supprimer',
                              style: TextStyle(
                                color: Theme.of(ctx).colorScheme.error,
                              ),
                            ),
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