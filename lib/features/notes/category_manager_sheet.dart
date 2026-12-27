import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/data/models.dart';
import '../../core/state/app_state.dart';
import '../../core/widgets/color_wheel_dialog.dart';

/// Sheet for adding, renaming, recolouring, reordering, and deleting note
/// categories. Deleting a category keeps all its notes (as Uncategorized).
class CategoryManagerSheet extends StatelessWidget {
  const CategoryManagerSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const CategoryManagerSheet(),
    );
  }

  static Future<void> showEditDialog(
    BuildContext context, {
    required AppState state,
    NoteCategory? existing,
  }) async {
    final ctrl = TextEditingController(text: existing?.name ?? '');
    Color color = existing != null ? Color(existing.colorValue) : state.notesColor;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(existing == null ? 'New category' : 'Edit category'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: ctrl,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Category name'),
              ),
              const SizedBox(height: 14),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showColorWheelDialog(
                    ctx,
                    initialColor: color,
                    title: 'Category colour',
                  );
                  if (picked != null) setState(() => color = picked);
                },
                icon: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: color,
                    shape: BoxShape.circle,
                  ),
                ),
                label: const Text('Pick colour'),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (ctrl.text.trim().isNotEmpty) Navigator.pop(ctx, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    final name = ctrl.text.trim();
    ctrl.dispose();
    if (saved == true && name.isNotEmpty) {
      if (existing == null) {
        await state.addCategory(name, color.toARGB32());
      } else {
        await state.updateCategory(
          existing.copyWith(name: name, colorValue: color.toARGB32()),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Text('Categories', style: theme.textTheme.titleLarge),
                  const Spacer(),
                  FilledButton.tonalIcon(
                    onPressed: () => showEditDialog(context, state: state),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                'Drag to reorder. Deleting a category keeps its notes uncategorized.',
                style: theme.textTheme.bodySmall,
              ),
            ),
            Flexible(
              child: ReorderableListView.builder(
                shrinkWrap: true,
                itemCount: state.categories.length,
                onReorder: (oldIdx, newIdx) =>
                    state.reorderCategories(oldIdx, newIdx),
                itemBuilder: (ctx, i) {
                  final cat = state.categories[i];
                  return ListTile(
                    key: ValueKey('cat_${cat.id}'),
                    leading: CircleAvatar(
                      radius: 10,
                      backgroundColor: Color(cat.colorValue),
                    ),
                    title: Text(cat.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Edit',
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          onPressed: () => showEditDialog(
                            context,
                            state: state,
                            existing: cat,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Delete category',
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: Colors.redAccent,
                          ),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (dCtx) => AlertDialog(
                                title: Text('Delete "${cat.name}"?'),
                                content: const Text(
                                  'All notes in this category will be kept safely as Uncategorized.',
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
                              await state.deleteCategory(cat.id);
                            }
                          },
                        ),
                        const Icon(Icons.drag_handle_rounded),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}
