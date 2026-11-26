class Utilisateur {
  const Utilisateur({
    required this.id,
    required this.email,
    required this.role,
    this.nom,
    this.prenom,
  });

  final String id;
  final String email;
  final String role; // apprenant | formateur | admin
  final String? nom;
  final String? prenom;

  /// « Nom Prénom » (nom d'abord).
  String get nomComplet => '${nom ?? ''} ${prenom ?? ''}'.trim();

  /// Texte pour la recherche : le nom et le prénom, dans les deux ordres.
  String get texteRecherche =>
      '${nom ?? ''} ${prenom ?? ''} ${prenom ?? ''} ${nom ?? ''}';

  /// Initiales : première lettre du nom, puis du prénom (« NT »).
  String get initiales {
    String l(String? s) {
      final t = (s ?? '').trim();
      return t.isEmpty ? '' : t.substring(0, 1).toUpperCase();
    }

    final i = '${l(nom)}${l(prenom)}';
    if (i.isNotEmpty) return i;
    return email.isEmpty ? '?' : email.substring(0, 1).toUpperCase();
  }

  factory Utilisateur.fromMap(Map<String, dynamic> m) => Utilisateur(
    id: m['id'] as String,
    email: (m['email'] as String?) ?? '',
    role: (m['role'] as String?) ?? 'apprenant',
    nom: m['nom'] as String?,
    prenom: m['prenom'] as String?,
  );
}

const rolesDisponibles = ['apprenant', 'formateur', 'admin'];

String libelleRole(String role) => switch (role) {
  'admin' => 'Administrateur',
  'formateur' => 'Formateur',
  _ => 'Apprenant',
};

class CategorieAdmin {
  const CategorieAdmin({
    required this.id,
    required this.nom,
    required this.nbFormations,
  });

  final String id;
  final String nom;
  final int nbFormations;

  factory CategorieAdmin.fromMap(Map<String, dynamic> m) {
    final agg = m['formations'];
    var n = 0;
    if (agg is List && agg.isNotEmpty && agg.first is Map) {
      n = ((agg.first as Map)['count'] as num?)?.toInt() ?? 0;
    }
    return CategorieAdmin(
      id: m['id'] as String,
      nom: m['nom'] as String,
      nbFormations: n,
    );
  }
}