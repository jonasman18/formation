import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/utils/errors.dart';
import '../../../shared/utils/lettres.dart';
import '../../gamification/data/gamification_service.dart';
import '../domain/quiz.dart';
import 'quiz_providers.dart';

class QuizPage extends ConsumerStatefulWidget {
  const QuizPage({super.key, required this.formationId, required this.quizId});

  final String formationId;
  final String quizId;

  @override
  ConsumerState<QuizPage> createState() => _QuizPageState();
}

class _QuizPageState extends ConsumerState<QuizPage> {
  // question -> choix sélectionné (un seul par question)
  final Map<String, Set<String>> _reponses = {};
  bool _busy = false;
  QuizResultat? _resultat;

  int _sansReponse(Quiz quiz) =>
      quiz.questions.where((q) => (_reponses[q.id] ?? {}).isEmpty).length;

  Future<void> _envoyer(Quiz quiz) async {
    final vides = _sansReponse(quiz);
    if (vides > 0) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Questions sans réponse'),
          content: Text(
            vides == 1
                ? 'Vous n\'avez pas répondu à 1 question. '
                      'Elle comptera comme fausse. Envoyer quand même ?'
                : 'Vous n\'avez pas répondu à $vides questions. '
                      'Elles compteront comme fausses. Envoyer quand même ?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Revenir au quiz'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Envoyer'),
            ),
          ],
        ),
      );
      if (ok != true || !mounted) return;
    }

    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final payload = {
        for (final e in _reponses.entries) e.key: e.value.toList(),
      };
      final res = await ref
          .read(quizRepositoryProvider)
          .soumettre(widget.quizId, payload);
      ref.invalidate(mesPointsProvider); // les points peuvent avoir changé
      if (mounted) setState(() => _resultat = res);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(humanError(e))));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _recommencer() {
    setState(() {
      _reponses.clear();
      _resultat = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return PageAsync<Quiz>(
      titre: 'Quiz',
      value: ref.watch(quizProvider(widget.quizId)),
      onRetry: () => ref.invalidate(quizProvider(widget.quizId)),
      enfants: (q) =>
          _resultat == null ? _formulaire(q) : _resultatView(q, _resultat!),
    );
  }

  List<Widget> _formulaire(Quiz quiz) {
    final theme = Theme.of(context);
    final total = quiz.questions.length;
    final repondues = total - _sansReponse(quiz);

    return [
      Text(quiz.titre, style: theme.textTheme.headlineSmall),
      const SizedBox(height: Esp.xs),
      Text('Note minimale pour réussir : ${quiz.noteMin} %.'),
      const SizedBox(height: Esp.m),
      BarreProgression(
        pourcentage: total == 0 ? 0 : (100 * repondues / total).round(),
        etiquette: '$repondues / $total question(s) répondue(s)',
      ),
      const SizedBox(height: Esp.l),
      for (var i = 0; i < total; i++)
        CarteSection(
          titre: '${i + 1}. ${quiz.questions[i].enonce}',
          enfants: [
            for (var k = 0; k < quiz.questions[i].choix.length; k++)
              _choix(quiz.questions[i].id, quiz.questions[i].choix[k], k),
          ],
        ),
      const SizedBox(height: Esp.s),
      BoutonChargement(
        label: 'Valider mes réponses',
        icone: Icons.check,
        labelChargement: 'Envoi…',
        chargement: _busy,
        onPressed: () => _envoyer(quiz),
      ),
      const SizedBox(height: Esp.xl),
    ];
  }

  Widget _choix(String questionId, dynamic choix, int index) {
    final choisi = (_reponses[questionId] ?? {}).contains(choix.id);
    return ListTile(
      contentPadding: EdgeInsets.zero,
      selected: choisi,
      leading: Icon(
        choisi ? Icons.radio_button_checked : Icons.radio_button_unchecked,
      ),
      title: Text('${lettreChoix(index)}. ${choix.texte}'),
      onTap: () => setState(() => _reponses[questionId] = {choix.id as String}),
    );
  }

  List<Widget> _resultatView(Quiz quiz, QuizResultat r) {
    final theme = Theme.of(context);
    final couleur = r.reussi ? couleurSucces(context) : theme.colorScheme.error;

    return [
      const SizedBox(height: Esp.l),
      Icon(
        r.reussi ? Icons.emoji_events : Icons.sentiment_dissatisfied,
        size: 72,
        color: couleur,
      ),
      const SizedBox(height: Esp.l),
      Center(
        child: Text(
          '${r.score} %',
          style: theme.textTheme.displayMedium?.copyWith(color: couleur),
        ),
      ),
      const SizedBox(height: Esp.s),
      Center(
        child: Text(
          r.reussi ? 'Bravo, quiz réussi !' : 'Quiz non réussi',
          style: theme.textTheme.titleLarge,
        ),
      ),
      const SizedBox(height: Esp.s),
      Center(
        child: Text(
          '${r.bonnes} bonne(s) réponse(s) sur ${r.total} '
          '(minimum requis : ${quiz.noteMin} %)',
          textAlign: TextAlign.center,
        ),
      ),
      const SizedBox(height: Esp.xl),
      FilledButton(onPressed: _recommencer, child: const Text('Recommencer')),
      const SizedBox(height: Esp.s),
      OutlinedButton(
        onPressed: () =>
            context.go('/catalogue/formation/${widget.formationId}/cours'),
        child: const Text('Retour au cours'),
      ),
    ];
  }
}