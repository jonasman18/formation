import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/ui/ui.dart';
import '../../../shared/utils/errors.dart';
import '../../../shared/widgets/learner_shell.dart';
import '../domain/app_notification.dart';
import 'notifications_providers.dart';

String _date(DateTime d) {
  String d2(int n) => n.toString().padLeft(2, '0');
  return '${d2(d.day)}/${d2(d.month)}/${d.year} ${d2(d.hour)}:${d2(d.minute)}';
}

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  Future<void> _agir(
    BuildContext context,
    Future<void> Function() action,
  ) async {
    try {
      await action();
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(humanError(e))));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nonLues = ref.watch(nonLuesProvider);
    final repo = ref.read(notificationsRepositoryProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return PageAsync<List<AppNotification>>(
      titre: 'Notifications',
      leading: const MenuButton(),
      actions: [
        if (nonLues > 0)
          TextButton(
            onPressed: () => _agir(context, repo.toutMarquerLu),
            child: const Text('Tout marquer lu'),
          ),
      ],
      value: ref.watch(notificationsProvider),
      onRetry: () => ref.invalidate(notificationsProvider),
      onRefresh: () async {
        ref.invalidate(notificationsProvider);
        await ref.read(notificationsProvider.future);
      },
      enfants: (items) {
        if (items.isEmpty) {
          return [
            const SizedBox(height: 80),
            const EtatVide(
              icone: Icons.notifications_none,
              message: 'Aucune notification.',
            ),
          ];
        }
        return [
          for (final n in items)
            Card(
              margin: const EdgeInsets.only(bottom: Esp.s),
              clipBehavior: Clip.antiAlias,
              // Les non lues ont un léger fond coloré.
              color: n.lue ? null : cs.primaryContainer.withValues(alpha: 0.35),
              child: ListTile(
                isThreeLine: (n.corps ?? '').isNotEmpty,
                onTap: n.lue
                    ? null
                    : () => _agir(context, () => repo.marquerLue(n.id)),
                leading: CircleAvatar(
                  backgroundColor: n.lue
                      ? cs.surfaceContainerHighest
                      : cs.primaryContainer,
                  foregroundColor: n.lue
                      ? cs.onSurfaceVariant
                      : cs.onPrimaryContainer,
                  child: Icon(
                    n.lue
                        ? Icons.notifications_none
                        : Icons.notifications_active,
                  ),
                ),
                title: Text(
                  n.titre,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: n.lue ? FontWeight.w400 : FontWeight.w600,
                  ),
                ),
                subtitle: Text(
                  '${(n.corps ?? '').isEmpty ? '' : '${n.corps}\n'}'
                  '${_date(n.createdAt)}',
                ),
                trailing: IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.close),
                  onPressed: () => _agir(context, () => repo.supprimer(n.id)),
                ),
              ),
            ),
        ];
      },
    );
  }
}