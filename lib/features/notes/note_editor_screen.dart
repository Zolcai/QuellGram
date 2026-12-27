import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';
import '../../core/data/models.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import '../../core/widgets/color_wheel_dialog.dart';
import '../security/pin_lock_screen.dart';

/// Rich Note Editor matching the clean full-bleed reference layout:
/// Checkmark / Undo / Redo / Menu top bar, timestamp + category selector,
/// bold title, rich styled body, interactive checklists, and floating pill toolbar.
class NoteEditorScreen extends StatefulWidget {
  const NoteEditorScreen({
    super.key,
    required this.initialNote,
    this.isNew = false,
  });

  final NoteItem initialNote;
  final bool isNew;

  @override
  State<NoteEditorScreen> createState() => _NoteEditorScreenState();
}

class _NoteEditorScreenState extends State<NoteEditorScreen> {
  final Uuid _uuid = const Uuid();
  late NoteItem _note;
  late TextEditingController _titleCtrl;
  late TextEditingController _bodyCtrl;
  late List<ChecklistItem> _checklist;

  // Undo / redo history stack for body text.
  final List<String> _undoStack = [];
  final List<String> _redoStack = [];
  bool _suppressHistory = false;
  bool _dirty = false;

  static const List<String> _fonts = [
    'System',
    'Serif',
    'Monospace',
  ];

  static const List<Color> _notePalette = [
    Color(0xFF1F2622),
    Color(0xFF1D2C3A),
    Color(0xFF2D2536),
    Color(0xFF33261F),
    Color(0xFFF6DF96),
    Color(0xFFEADFC8),
    Color(0xFFD5E8D4),
    Color(0xFFD8E6F3),
    Color(0xFFF5D5DC),
    Color(0xFFFFFFFF),
  ];

  @override
  void initState() {
    super.initState();
    _note = widget.initialNote;
    _titleCtrl = TextEditingController(text: _note.title);
    _bodyCtrl = TextEditingController(text: _note.body);
    _checklist = List<ChecklistItem>.from(_note.checklist);
    _undoStack.add(_bodyCtrl.text);

    _titleCtrl.addListener(() => _dirty = true);
    _bodyCtrl.addListener(_onBodyChanged);
  }

  void _onBodyChanged() {
    _dirty = true;
    if (_suppressHistory) return;
    final current = _bodyCtrl.text;
    if (_undoStack.isEmpty || _undoStack.last != current) {
      _undoStack.add(current);
      if (_undoStack.length > 40) _undoStack.removeAt(0);
      _redoStack.clear();
      setState(() {});
    }
  }

  void _undo() {
    if (_undoStack.length <= 1) return;
    _suppressHistory = true;
    final latest = _undoStack.removeLast();
    _redoStack.add(latest);
    _bodyCtrl.text = _undoStack.last;
    _bodyCtrl.selection = TextSelection.collapsed(offset: _bodyCtrl.text.length);
    _suppressHistory = false;
    setState(() {});
  }

  void _redo() {
    if (_redoStack.isEmpty) return;
    _suppressHistory = true;
    final next = _redoStack.removeLast();
    _undoStack.add(next);
    _bodyCtrl.text = next;
    _bodyCtrl.selection = TextSelection.collapsed(offset: _bodyCtrl.text.length);
    _suppressHistory = false;
    setState(() {});
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<bool> _persistAndClose() async {
    final state = context.read<AppState>();
    final title = _titleCtrl.text.trim();
    final body = _bodyCtrl.text;
    final hasContent =
        title.isNotEmpty || body.trim().isNotEmpty || _checklist.isNotEmpty;

    if (!widget.isNew || hasContent) {
      if (_note.isProtected && !state.security.isDekUnlocked) {
        final ok = await PinLockScreen.ensureUnlocked(
          context,
          security: state.security,
          forHiddenArea: _note.isHidden,
        );
        if (!ok) return false;
      }
      final updated = _note.copyWith(
        title: title,
        body: body,
        checklist: _checklist,
        updatedAt: _dirty ? DateTime.now() : _note.updatedAt,
      );
      await state.saveNote(updated);
    }
    return true;
  }

  void _insertLinePrefix(String prefix) {
    final text = _bodyCtrl.text;
    final sel = _bodyCtrl.selection;
    final pos = sel.isValid ? sel.start : text.length;
    final insert = (pos == 0 || text[pos - 1] == '\n') ? prefix : '\n$prefix';
    final next = text.replaceRange(pos, pos, insert);
    _bodyCtrl.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: pos + insert.length),
    );
  }

  void _addChecklistRow() {
    setState(() {
      _dirty = true;
      _checklist.add(ChecklistItem(id: _uuid.v4(), text: ''));
    });
  }

  Future<void> _toggleLock(AppState state) async {
    if (!_note.isLocked && !state.security.isDekUnlocked) {
      final ok = await PinLockScreen.ensureUnlocked(
        context,
        security: state.security,
      );
      if (!ok) return;
    }
    setState(() {
      _dirty = true;
      _note = _note.copyWith(isLocked: !_note.isLocked);
    });
  }

  Future<void> _toggleHide(AppState state) async {
    if (!_note.isHidden && !state.security.isDekUnlocked) {
      final ok = await PinLockScreen.ensureUnlocked(
        context,
        security: state.security,
      );
      if (!ok) return;
    }
    setState(() {
      _dirty = true;
      _note = _note.copyWith(isHidden: !_note.isHidden);
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _note.isHidden
                ? 'Note will be hidden in Progress → 3-dot menu → Hidden Notes.'
                : 'Note is visible again in your normal Notes list.',
          ),
        ),
      );
    }
  }

  void _openFormatSheet(Color bgColor, Color fgColor) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) {
          final st = _note.style;
          void update(NoteStyle next) {
            setState(() {
              _dirty = true;
              _note = _note.copyWith(style: next);
            });
            setSheet(() {});
          }

          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Text formatting',
                      style: Theme.of(ctx).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 14),
                    // Bold, Italic, Underline + Alignment
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilterChip(
                          label: const Text(
                            'B',
                            style: TextStyle(fontWeight: FontWeight.w900),
                          ),
                          selected: st.isBold,
                          onSelected: (v) => update(st.copyWith(isBold: v)),
                        ),
                        FilterChip(
                          label: const Text(
                            'I',
                            style: TextStyle(fontStyle: FontStyle.italic),
                          ),
                          selected: st.isItalic,
                          onSelected: (v) => update(st.copyWith(isItalic: v)),
                        ),
                        FilterChip(
                          label: const Text(
                            'U',
                            style: TextStyle(
                              decoration: TextDecoration.underline,
                            ),
                          ),
                          selected: st.isUnderline,
                          onSelected: (v) => update(st.copyWith(isUnderline: v)),
                        ),
                        const SizedBox(width: 6),
                        for (final entry in const [
                          ('left', Icons.format_align_left_rounded),
                          ('center', Icons.format_align_center_rounded),
                          ('right', Icons.format_align_right_rounded),
                        ])
                          IconButton.filledTonal(
                            isSelected: st.textAlign == entry.$1,
                            onPressed: () =>
                                update(st.copyWith(textAlign: entry.$1)),
                            icon: Icon(entry.$2, size: 19),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Font family
                    Text('Font', style: Theme.of(ctx).textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      children: _fonts
                          .map(
                            (f) => ChoiceChip(
                              label: Text(f),
                              selected: st.fontFamily == f,
                              onSelected: (_) =>
                                  update(st.copyWith(fontFamily: f)),
                            ),
                          )
                          .toList(),
                    ),
                    const SizedBox(height: 14),
                    // Font size
                    Row(
                      children: [
                        Text(
                          'Size: ${st.fontSize.round()}',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                        Expanded(
                          child: Slider(
                            value: st.fontSize.clamp(12, 26),
                            min: 12,
                            max: 26,
                            divisions: 14,
                            onChanged: (v) =>
                                update(st.copyWith(fontSize: v)),
                          ),
                        ),
                      ],
                    ),
                    // Text colour & highlight colour
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showColorWheelDialog(
                                ctx,
                                initialColor: st.textColor != null
                                    ? Color(st.textColor!)
                                    : fgColor,
                                title: 'Text colour',
                              );
                              if (picked != null) {
                                update(st.copyWith(textColor: picked.toARGB32()));
                              }
                            },
                            icon: const Icon(Icons.format_color_text_rounded, size: 18),
                            label: const Text('Text colour'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showColorWheelDialog(
                                ctx,
                                initialColor: st.highlightColor != null
                                    ? Color(st.highlightColor!)
                                    : const Color(0xFFFFE57F),
                                title: 'Highlight colour',
                              );
                              if (picked != null) {
                                update(
                                  st.copyWith(highlightColor: picked.toARGB32()),
                                );
                              }
                            },
                            icon: const Icon(Icons.highlight_rounded, size: 18),
                            label: const Text('Highlight'),
                          ),
                        ),
                      ],
                    ),
                    if (st.highlightColor != null || st.textColor != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => update(
                            st.copyWith(
                              clearHighlight: true,
                              clearTextColor: true,
                            ),
                          ),
                          child: const Text('Reset colours'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  TextAlign _resolveAlign(String align) {
    switch (align) {
      case 'center':
        return TextAlign.center;
      case 'right':
        return TextAlign.right;
      default:
        return TextAlign.left;
    }
  }

  String? _resolveFont(String family) {
    switch (family) {
      case 'Serif':
        return 'serif';
      case 'Monospace':
        return 'monospace';
      default:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final bgColor = Color(_note.colorValue);
    final autoFg = ColorUtils.readableOn(bgColor);
    final mutedFg = ColorUtils.mutedOn(bgColor);
    final st = _note.style;

    final bodyTextColor = st.textColor != null
        ? ColorUtils.ensureVisibleAccent(
            Color(st.textColor!),
            bgColor,
            minContrast: 2.8,
          )
        : autoFg;

    final catName = state.categories
            .where((c) => c.id == _note.categoryId)
            .map((c) => c.name)
            .firstOrNull ??
        'Uncategorized';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _persistAndClose();
        if (ok && context.mounted) Navigator.pop(context);
      },
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          backgroundColor: bgColor,
          foregroundColor: autoFg,
          leading: IconButton(
            tooltip: 'Save & close',
            icon: const Icon(Icons.check_rounded),
            onPressed: () async {
              final ok = await _persistAndClose();
              if (ok && context.mounted) Navigator.pop(context);
            },
          ),
          title: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                tooltip: 'Undo',
                onPressed: _undoStack.length > 1 ? _undo : null,
                icon: Icon(
                  Icons.undo_rounded,
                  color: _undoStack.length > 1
                      ? autoFg
                      : autoFg.withValues(alpha: 0.35),
                ),
              ),
              IconButton(
                tooltip: 'Redo',
                onPressed: _redoStack.isNotEmpty ? _redo : null,
                icon: Icon(
                  Icons.redo_rounded,
                  color: _redoStack.isNotEmpty
                      ? autoFg
                      : autoFg.withValues(alpha: 0.35),
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: _note.isPinned ? 'Unpin' : 'Pin note',
              icon: Icon(
                _note.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              ),
              onPressed: () => setState(() {
                _dirty = true;
                _note = _note.copyWith(isPinned: !_note.isPinned);
              }),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (v) async {
                if (v == 'lock') await _toggleLock(state);
                if (v == 'hide') await _toggleHide(state);
                if (v == 'trash') {
                  await state.trashNote(_note.id);
                  if (context.mounted) Navigator.pop(context);
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'lock',
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      _note.isLocked
                          ? Icons.lock_open_rounded
                          : Icons.lock_outline_rounded,
                    ),
                    title: Text(_note.isLocked ? 'Unlock note' : 'Lock with PIN'),
                  ),
                ),
                PopupMenuItem(
                  value: 'hide',
                  child: ListTile(
                    dense: true,
                    leading: Icon(
                      _note.isHidden
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                    ),
                    title: Text(_note.isHidden ? 'Unhide note' : 'Hide note'),
                  ),
                ),
                if (!widget.isNew)
                  const PopupMenuItem(
                    value: 'trash',
                    child: ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.delete_outline_rounded,
                        color: Colors.redAccent,
                      ),
                      title: Text('Move to Trash'),
                    ),
                  ),
              ],
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                children: [
                  // Meta row: date + category selector (matching reference screenshot)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                    child: Row(
                      children: [
                        Text(
                          DateFormat('MM-dd, h:mm a').format(_note.updatedAt),
                          style: TextStyle(fontSize: 12.5, color: mutedFg),
                        ),
                        if (_note.isLocked) ...[
                          const SizedBox(width: 8),
                          Icon(Icons.lock_rounded, size: 13, color: mutedFg),
                        ],
                        if (_note.isHidden) ...[
                          const SizedBox(width: 6),
                          Icon(Icons.visibility_off_rounded, size: 13, color: mutedFg),
                        ],
                        const Spacer(),
                        PopupMenuButton<String?>(
                          onSelected: (catId) => setState(() {
                            _dirty = true;
                            _note = catId == null
                                ? _note.copyWith(clearCategory: true)
                                : _note.copyWith(categoryId: catId);
                          }),
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: null,
                              child: Text('Uncategorized'),
                            ),
                            ...state.categories.map(
                              (c) => PopupMenuItem(
                                value: c.id,
                                child: Text(c.name),
                              ),
                            ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: autoFg.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.folder_outlined, size: 14, color: autoFg),
                                const SizedBox(width: 5),
                                Text(
                                  catName,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: autoFg,
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_drop_down_rounded,
                                  size: 16,
                                  color: autoFg,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Scrollable title + body + checklists
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 100),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _titleCtrl,
                            textCapitalization: TextCapitalization.sentences,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: autoFg,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Title',
                              hintStyle: TextStyle(color: mutedFg),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _bodyCtrl,
                            maxLines: null,
                            minLines: 6,
                            textAlign: _resolveAlign(st.textAlign),
                            style: TextStyle(
                              fontFamily: _resolveFont(st.fontFamily),
                              fontSize: st.fontSize,
                              fontWeight:
                                  st.isBold ? FontWeight.w700 : FontWeight.w400,
                              fontStyle: st.isItalic
                                  ? FontStyle.italic
                                  : FontStyle.normal,
                              decoration: st.isUnderline
                                  ? TextDecoration.underline
                                  : TextDecoration.none,
                              color: bodyTextColor,
                              backgroundColor: st.highlightColor != null
                                  ? Color(st.highlightColor!)
                                      .withValues(alpha: 0.45)
                                  : null,
                              height: 1.48,
                            ),
                            decoration: InputDecoration(
                              hintText: 'Note here',
                              hintStyle: TextStyle(color: mutedFg),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                          if (_checklist.isNotEmpty) ...[
                            const SizedBox(height: 14),
                            for (int i = 0; i < _checklist.length; i++)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Row(
                                  children: [
                                    Checkbox(
                                      value: _checklist[i].checked,
                                      activeColor: autoFg,
                                      checkColor: bgColor,
                                      side: BorderSide(color: autoFg),
                                      onChanged: (v) {
                                        setState(() {
                                          _dirty = true;
                                          _checklist[i] = _checklist[i]
                                              .copyWith(checked: v ?? false);
                                        });
                                      },
                                    ),
                                    Expanded(
                                      child: TextFormField(
                                        key: ValueKey('chk_${_checklist[i].id}'),
                                        initialValue: _checklist[i].text,
                                        style: TextStyle(
                                          color: autoFg,
                                          decoration: _checklist[i].checked
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: 'Checklist item…',
                                          hintStyle: TextStyle(color: mutedFg),
                                          filled: false,
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                        ),
                                        onChanged: (val) {
                                          _dirty = true;
                                          _checklist[i] =
                                              _checklist[i].copyWith(text: val);
                                        },
                                      ),
                                    ),
                                    IconButton(
                                      icon: Icon(
                                        Icons.close_rounded,
                                        size: 16,
                                        color: mutedFg,
                                      ),
                                      onPressed: () => setState(() {
                                        _dirty = true;
                                        _checklist.removeAt(i);
                                      }),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  // Floating bottom pill toolbar matching reference opljor.png
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: bgColor.computeLuminance() > 0.5
                            ? Colors.white.withValues(alpha: 0.92)
                            : const Color(0xFF1A1F1C),
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.16),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            TextButton(
                              onPressed: () => _openFormatSheet(bgColor, autoFg),
                              child: const Text(
                                'Aa',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Add checklist item',
                              icon: const Icon(Icons.check_box_outlined),
                              onPressed: _addChecklistRow,
                            ),
                            IconButton(
                              tooltip: 'Bullet list',
                              icon: const Icon(Icons.format_list_bulleted_rounded),
                              onPressed: () => _insertLinePrefix('• '),
                            ),
                            IconButton(
                              tooltip: 'Numbered list',
                              icon: const Icon(Icons.format_list_numbered_rounded),
                              onPressed: () => _insertLinePrefix('1. '),
                            ),
                            IconButton(
                              tooltip: 'Note colour',
                              icon: const Icon(Icons.palette_outlined),
                              onPressed: () async {
                                final picked = await showColorWheelDialog(
                                  context,
                                  initialColor: bgColor,
                                  title: 'Note colour',
                                  presets: _notePalette,
                                );
                                if (picked != null && mounted) {
                                  setState(() {
                                    _dirty = true;
                                    _note = _note.copyWith(
                                      colorValue: picked.toARGB32(),
                                    );
                                  });
                                }
                              },
                            ),
                            IconButton(
                              tooltip: _note.isLocked ? 'Unlock' : 'Lock',
                              icon: Icon(
                                _note.isLocked
                                    ? Icons.lock_rounded
                                    : Icons.lock_outline_rounded,
                              ),
                              onPressed: () => _toggleLock(state),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
