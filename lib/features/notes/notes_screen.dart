import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/brand/phoenix_mascot.dart';
import '../../core/data/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import '../../core/theme/grove_theme.dart';
import '../../core/widgets/color_wheel_dialog.dart';
import '../link/link_device_screen.dart';
import '../security/pin_lock_screen.dart';
import 'category_manager_sheet.dart';
import 'note_editor_screen.dart';
import 'trash_screen.dart';

/// S3: Notes grid screen matching reference screenshot (without any VIP badge).
class NotesScreen extends StatefulWidget {
  const NotesScreen({super.key});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  String? _selectedCategoryId; // null == All
  bool _searching = false;
  final TextEditingController _searchCtrl = TextEditingController();
  NoteSortMode _sortMode = NoteSortMode.editedDesc;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  List<NoteItem> _filteredAndSorted(AppState state) {
    final q = _searchCtrl.text.trim().toLowerCase();
    // STRICT: Hidden notes NEVER appear in normal lists or search.
    final list = state.visibleNotes.where((n) {
      if (_selectedCategoryId != null && n.categoryId != _selectedCategoryId) {
        return false;
      }
      if (q.isEmpty) return true;
      // Locked notes never leak their content into search.
      if (n.isLocked) return false;
      final inTitle = n.title.toLowerCase().contains(q);
      final inBody = n.body.toLowerCase().contains(q);
      final inChecklist =
          n.checklist.any((c) => c.text.toLowerCase().contains(q));
      return inTitle || inBody || inChecklist;
    }).toList();

    list.sort((a, b) {
      if (a.isPinned != b.isPinned) return a.isPinned ? -1 : 1;
      switch (_sortMode) {
        case NoteSortMode.editedDesc:
          return b.updatedAt.compareTo(a.updatedAt);
        case NoteSortMode.createdDesc:
          return b.createdAt.compareTo(a.createdAt);
        case NoteSortMode.titleAsc:
          return a.title.toLowerCase().compareTo(b.title.toLowerCase());
        case NoteSortMode.color:
          return a.colorValue.compareTo(b.colorValue);
      }
    });
    return list;
  }

  Future<void> _openNote(AppState state, NoteItem note) async {
    NoteItem editable = note;
    if (note.isLocked) {
      final unlocked = await PinLockScreen.ensureUnlocked(
        context,
        security: state.security,
        allowBiometrics: true,
        title: 'Locked note',
        subtitle: 'Enter your PIN or use biometrics to view this note.',
      );
      if (!unlocked) return;
      try {
        editable = await state.decryptNote(note);
      } catch (_) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Could not decrypt this note.')),
          );
        }
        return;
      }
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => NoteEditorScreen(initialNote: editable),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final accent = ColorUtils.ensureVisibleAccent(
      state.notesColor,
      theme.colorScheme.surface,
    );
    final onAccent = ColorUtils.readableOn(accent);
    final notes = _filteredAndSorted(state);

    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1100 ? 4 : (width >= 720 ? 3 : 2);

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Manage categories',
          icon: Icon(Icons.menu_rounded, color: accent),
          onPressed: () => CategoryManagerSheet.show(context),
        ),
        title: _searching
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search notes…',
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
                onChanged: (_) => setState(() {}),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Notes'),
                  if (notes.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: ColorUtils.softTint(
                          state.notesColor,
                          isDark: theme.brightness == Brightness.dark,
                        ),
                        borderRadius: BorderRadius.circular(99),
                      ),
                      child: Text(
                        '${notes.length}',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: accent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
        actions: [
          IconButton(
            tooltip: _searching ? 'Close search' : 'Search',
            icon: Icon(_searching ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () => setState(() {
              _searching = !_searching;
              if (!_searching) _searchCtrl.clear();
            }),
          ),
          PopupMenuButton<String>(
            tooltip: 'More options',
            onSelected: (v) async {
              switch (v) {
                case 'sort_edited':
                  setState(() => _sortMode = NoteSortMode.editedDesc);
                  break;
                case 'sort_created':
                  setState(() => _sortMode = NoteSortMode.createdDesc);
                  break;
                case 'sort_title':
                  setState(() => _sortMode = NoteSortMode.titleAsc);
                  break;
                case 'sort_color':
                  setState(() => _sortMode = NoteSortMode.color);
                  break;
                case 'categories':
                  await CategoryManagerSheet.show(context);
                  break;
                case 'trash':
                  if (mounted) {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TrashScreen()),
                    );
                  }
                  break;
                case 'color':
                  final picked = await showColorWheelDialog(
                    context,
                    initialColor: state.notesColor,
                    title: 'Notes theme colour',
                  );
                  if (picked != null) {
                    await state.setSectionColor(AppSection.notes, picked);
                  }
                  break;
                case 'pin':
                  if (!mounted) break;
                  await Navigator.push(
                    context,
                    MaterialPageRoute(
                      fullscreenDialog: true,
                      builder: (_) => PinLockScreen(
                        security: state.security,
                        mode: state.security.hasPin
                            ? PinScreenMode.change
                            : PinScreenMode.setup,
                      ),
                    ),
                  );
                  break;
                case 'link':
                  if (mounted) await LinkDeviceScreen.open(context);
                  break;
                case 'scan_qr':
                  if (mounted) {
                    await LinkDeviceScreen.open(
                      context,
                      openScannerImmediately: true,
                    );
                  }
                  break;
              }
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: 'sort_edited',
                child: Text('Sort: Edited date'),
              ),
              const PopupMenuItem(
                value: 'sort_created',
                child: Text('Sort: Created date'),
              ),
              const PopupMenuItem(
                value: 'sort_title',
                child: Text('Sort: Title'),
              ),
              const PopupMenuItem(
                value: 'sort_color',
                child: Text('Sort: Colour'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'categories',
                child: Text('Manage categories'),
              ),
              PopupMenuItem(
                value: 'trash',
                child: Text('Trash (${state.trashedNotes.length})'),
              ),
              const PopupMenuItem(
                value: 'color',
                child: Text('Section colour'),
              ),
              const PopupMenuItem(
                value: 'link',
                child: Text('Link a Device'),
              ),
              const PopupMenuItem(
                value: 'scan_qr',
                child: Text('Scan barcode / QR'),
              ),
              PopupMenuItem(
                value: 'pin',
                child: Text(state.security.hasPin ? 'Change PIN' : 'Set PIN'),
              ),
            ],
          ),
        ],
      ),
      body: Column(
        children: [
          // Horizontal category chips: All, Home, Work, ..., +
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              children: [
                _CategoryChip(
                  label: 'All',
                  selected: _selectedCategoryId == null,
                  accent: accent,
                  onAccent: onAccent,
                  onTap: () => setState(() => _selectedCategoryId = null),
                ),
                for (final c in state.categories) ...[
                  const SizedBox(width: 8),
                  _CategoryChip(
                    label: c.name,
                    selected: _selectedCategoryId == c.id,
                    accent: Color(c.colorValue),
                    onAccent: ColorUtils.readableOn(Color(c.colorValue)),
                    onTap: () => setState(() => _selectedCategoryId = c.id),
                  ),
                ],
                const SizedBox(width: 8),
                ActionChip(
                  tooltip: 'Add category',
                  avatar: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('New'),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(99),
                  ),
                  onPressed: () => CategoryManagerSheet.showEditDialog(
                    context,
                    state: state,
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: notes.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          PhoenixMascot(
                            key: const Key('notes_phoenix_watermark'),
                            pose: PhoenixPose.watermark,
                            size: 112,
                            color: accent,
                            animate: false,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _searching ? 'No matching notes' : 'No notes yet',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Tap + to capture ideas, checklists, or PIN-encrypted notes.',
                            style: theme.textTheme.bodySmall,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 10, 14, 96),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                      childAspectRatio: 0.96,
                    ),
                    itemCount: notes.length,
                    itemBuilder: (ctx, i) {
                      final note = notes[i];
                      return _NoteCard(
                        note: note,
                        onTap: () => _openNote(state, note),
                        onLongPress: () => _showNoteActions(state, note),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        heroTag: 'notes_fab',
        backgroundColor: accent,
        foregroundColor: onAccent,
        shape: const CircleBorder(),
        onPressed: () async {
          final draft = state.newDraftNote(categoryId: _selectedCategoryId);
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => NoteEditorScreen(initialNote: draft, isNew: true),
            ),
          );
        },
        child: const Icon(Icons.add_rounded, size: 30),
      ),
    );
  }

  void _showNoteActions(AppState state, NoteItem note) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                note.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              ),
              title: Text(note.isPinned ? 'Unpin note' : 'Pin note'),
              onTap: () async {
                Navigator.pop(ctx);
                await state.saveNote(note.copyWith(isPinned: !note.isPinned));
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded, color: Colors.redAccent),
              title: const Text('Move to Trash'),
              onTap: () async {
                Navigator.pop(ctx);
                await state.trashNote(note.id);
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.label,
    required this.selected,
    required this.accent,
    required this.onAccent,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color accent;
  final Color onAccent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: selected ? accent : theme.colorScheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(99),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                color: selected ? onAccent : theme.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({
    required this.note,
    required this.onTap,
    required this.onLongPress,
  });

  final NoteItem note;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final bg = Color(note.colorValue);
    final fg = ColorUtils.readableOn(bg);
    final muted = ColorUtils.mutedOn(bg);
    final dateStr = DateFormat('yyyy-MM-dd').format(note.updatedAt);

    // Locked notes NEVER show a preview of title or body.
    final preview = note.isLocked
        ? ''
        : [
            if (note.title.trim().isNotEmpty) note.title.trim(),
            if (note.body.trim().isNotEmpty) note.body.trim(),
            if (note.body.trim().isEmpty && note.checklist.isNotEmpty)
              note.checklist
                  .take(4)
                  .map((c) => '${c.checked ? '☑' : '☐'} ${c.text}')
                  .join('\n'),
          ].join('\n');

    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: fg.withValues(alpha: 0.08)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  if (note.isPinned)
                    Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: PhoenixFeather(
                        key: const Key('note_pinned_feather'),
                        size: 16,
                        color: fg,
                        opacity: 0.68,
                      ),
                    ),
                  const Spacer(),
                  if (note.isLocked)
                    Icon(Icons.lock_rounded, size: 15, color: muted),
                ],
              ),
              Expanded(
                child: note.isLocked
                    ? Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.lock_outline_rounded, size: 30, color: muted),
                            const SizedBox(height: 6),
                            Text(
                              'Locked note',
                              style: TextStyle(
                                color: fg,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            Text(
                              'Tap to unlock',
                              style: TextStyle(color: muted, fontSize: 11),
                            ),
                          ],
                        ),
                      )
                    : Text(
                        preview.isNotEmpty ? preview : 'Empty note',
                        maxLines: 6,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                          color: preview.isNotEmpty ? fg : muted,
                          fontSize: 13.8,
                          height: 1.38,
                          fontWeight: note.title.trim().isNotEmpty
                              ? FontWeight.w500
                              : FontWeight.w400,
                        ),
                      ),
              ),
              const SizedBox(height: 8),
              Text(
                dateStr,
                style: TextStyle(
                  fontSize: 11.5,
                  color: muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
