import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/supabase/supabase_providers.dart';

class CertificatException implements Exception {
  CertificatException(this.message);
  final String message;
  @override
  String toString() => message;
}

final certificatsServiceProvider = Provider<CertificatsService>(
  (ref) => CertificatsService(ref.watch(supabaseClientProvider)),
);

class CertificatsService {
  CertificatsService(this._client);
  final SupabaseClient _client;

  /// Génère (ou récupère) le certificat et renvoie un lien PDF valable 1 h.
  Future<String> obtenirUrl(String formationId) async {
    try {
      final res = await _client.functions.invoke(
        'generer-certificat',
        body: {'formation_id': formationId},
      );
      final data = res.data;
      final url = data is Map ? data['url'] as String? : null;
      if (url == null) throw CertificatException('Certificat indisponible.');
      return url;
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map && d['error'] != null
          ? '${d['error']}'
          : 'Erreur ${e.status}.';
      throw CertificatException(msg);
    }
  }

  /// Ouvre le certificat. Sur mobile, le PDF est téléchargé une seule fois
  /// puis relu depuis le stockage de l'appareil (sauf si [forcer]).
  Future<void> ouvrir(String formationId, {bool forcer = false}) async {
    if (kIsWeb) {
      final url = await obtenirUrl(formationId);
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      return;
    }

    final fichier = await _fichierLocal(formationId);
    if (forcer || !await fichier.exists()) {
      final url = await obtenirUrl(formationId);
      final reponse = await http
          .get(Uri.parse(url))
          .timeout(const Duration(seconds: 60));
      final octets = reponse.bodyBytes;
      final pdfValide =
          octets.length > 4 &&
          String.fromCharCodes(octets.sublist(0, 4)) == '%PDF';
      if (reponse.statusCode != 200 || !pdfValide) {
        throw CertificatException('Téléchargement impossible. Réessayez.');
      }
      // écriture dans un fichier temporaire puis renommage (pas de PDF tronqué)
      final tmp = File('${fichier.path}.tmp');
      await tmp.writeAsBytes(octets, flush: true);
      await tmp.rename(fichier.path);
    }

    final r = await OpenFilex.open(fichier.path, type: 'application/pdf');
    if (r.type != ResultType.done) {
      throw CertificatException(
        'Aucune application disponible pour ouvrir ce PDF.',
      );
    }
  }

  Future<File> _fichierLocal(String formationId) async {
    final base = await getApplicationDocumentsDirectory();
    final dossier = Directory('${base.path}/certificats');
    if (!await dossier.exists()) await dossier.create(recursive: true);
    final uid = _client.auth.currentUser?.id ?? 'anonyme';
    return File('${dossier.path}/${uid}_$formationId.pdf');
  }
}