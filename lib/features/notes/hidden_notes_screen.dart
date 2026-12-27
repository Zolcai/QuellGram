import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../core/data/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import 'note_editor_screen.dart';

/// PIN-gated Hidden Notes vault opened from Progress → 3-dot menu → Hidden Notes.
/// Automatically locks again immediately when leaving or backgrounding the app.
class HiddenNotesScreen extends StatefulWidget {
  const HiddenNotesScreen({super.key});

  @override
  State<HiddenNotesScreen> createState() => _HiddenNotesScreenState();
}

class _HiddenNotesScreenState extends State<HiddenNotesScreen>
    with WidgetsBindingObserver {
  late final AppState _appState;

  @override
  void initState() {
    super.initState();
    _appState = context.read<AppState>();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.hidden) {
      _appState.security.lockHiddenArea();
      if (mounted) Navigator.of(context).popUntil((r) => r.isFirst);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // STRICT: Always re-lock hidden area immediately on leaving.
    _appState.security.lockHiddenArea();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final theme = Theme.of(context);
    final hidden = state.hiddenNotes;

    if (!state.security.isHiddenAreaUnlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('Hidden Notes')),
        body: const Center(child: Text('Area locked.')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Hidden Notes'),
        actions: [
          IconButton(
            tooltip: 'Lock & leave',
            icon: const Icon(Icons.lock_outline_rounded),
            onPressed: () {
              state.security.lockHiddenArea();
              Navigator.pop(context);
            },
          ),
        ],
      ),
      body: hidden.isEmpty
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.visibility_off_outlined,
                      size: 46,
                      color: theme.textTheme.bodySmall?.color,
                    ),
                    const SizedBox(height: 12),
                    Text('No hidden notes', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 6),
                    Text(
                      'Hide any note from its editor menu. Hidden notes stay encrypted and never show in lists or search.',
                      style: theme.textTheme.bodySmall,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: hidden.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (ctx, i) {
                    final note = hidden[i];
                    return FutureBuilder<NoteItem>(
                      future: state.decryptNote(note),
                      builder: (ctx, snap) {
                        final dec = snap.data;
                        final bg = Color(note.colorValue);
                        final fg = ColorUtils.readableOn(bg);
                        return Card(
                          color: bg,
                          child: ListTile(
                            onTap: dec == null
                                ? null
                                : () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            NoteEditorScreen(initialNote: dec),
                                      ),
                                    ),
                            title: Text(
                              dec == null
                                  ? 'Decrypting…'
                                  : (dec.title.isNotEmpty
                                      ? dec.title
                                      : 'Untitled hidden note'),
                              style: TextStyle(
                                color: fg,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              dec == null
                                  ? ''
                                  : '${dec.body.trim().replaceAll('\n', ' ')} · ${DateFormat('MMM d').format(note.updatedAt)}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(color: ColorUtils.mutedOn(bg)),
                            ),
                            trailing: IconButton(
                              tooltip: 'Unhide note',
                              icon: Icon(Icons.visibility_rounded, color: fg),
                              onPressed: dec == null
                                  ? null
                                  : () async {
                                      await state.saveNote(
                                        dec.copyWith(isHidden: false),
                                      );
                                    },
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
    );
  }
}
