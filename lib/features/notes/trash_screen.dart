import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/state/app_state.dart';

/// Trash bin screen allowing users to restore or permanently delete notes.
class TrashScreen extends StatelessWidget {
  const TrashScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final trashed = state.trashedNotes;

    return Scaffold(
      appBar: AppBar(title: const Text('Trash')),
      body: trashed.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.delete_outline_rounded,
                    size: 46,
                    color: theme.textTheme.bodySmall?.color,
                  ),
                  const SizedBox(height: 10),
                  Text('Trash is empty', style: theme.textTheme.titleMedium),
                ],
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: trashed.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final n = trashed[i];
                    final title = n.isLocked
                        ? 'Locked note'
                        : (n.title.isNotEmpty ? n.title : 'Untitled note');
                    final subtitle = n.isLocked
                        ? 'Encrypted · Restore to unlock'
                        : (n.body.trim().isNotEmpty
                            ? n.body.trim().split('\n').first
                            : 'Empty note');
                    return Card(
                      child: ListTile(
                        leading: Icon(
                          n.isLocked
                              ? Icons.lock_outline_rounded
                              : Icons.description_outlined,
                        ),
                        title: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text(
                          '$subtitle · ${DateFormat('MMM d').format(n.trashedAt ?? n.updatedAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Restore note',
                              icon: const Icon(Icons.restore_from_trash_rounded),
                              onPressed: () => state.restoreNote(n.id),
                            ),
                            IconButton(
                              tooltip: 'Delete forever',
                              icon: const Icon(
                                Icons.delete_forever_rounded,
                                color: Colors.redAccent,
                              ),
                              onPressed: () async {
                                final ok = await showDialog<bool>(
                                  context: context,
                                  builder: (dCtx) => AlertDialog(
                                    title: const Text('Delete forever?'),
                                    content: const Text(
                                      'This note cannot be recovered after permanent deletion.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(dCtx, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: Colors.redAccent,
                                          foregroundColor: Colors.white,
                                        ),
                                        onPressed: () => Navigator.pop(dCtx, true),
                                        child: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                );
                                if (ok == true) {
                                  await state.deleteNotePermanently(n.id);
                                }
                              },
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
    );
  }
}
