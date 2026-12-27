import 'package:flutter/material.dart';
import '../../core/theme/color_utils.dart';
import 'mdi_icon_registry.dart';

/// Resolves an MDI icon key safely, with a sensible fallback.
IconData resolveMdiIcon(String key) {
  return kMdiIcons[key] ??
      kMdiIcons['checkCircleOutline'] ??
      Icons.check_circle_outline;
}

/// Converts camelCase icon names like `bookOpenVariant` into `book open variant`.
String _humanize(String key) {
  return key
      .replaceAllMapped(RegExp(r'([a-z0-9])([A-Z])'), (m) => '${m[1]} ${m[2]}')
      .toLowerCase();
}

/// Full searchable Material Design Icons picker (7,000+ icons, 100% offline).
Future<String?> showMdiIconPicker(
  BuildContext context, {
  required String selectedKey,
  required Color accentColor,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MdiIconPickerSheet(
      selectedKey: selectedKey,
      accentColor: accentColor,
    ),
  );
}

class _MdiIconPickerSheet extends StatefulWidget {
  const _MdiIconPickerSheet({
    required this.selectedKey,
    required this.accentColor,
  });

  final String selectedKey;
  final Color accentColor;

  @override
  State<_MdiIconPickerSheet> createState() => _MdiIconPickerSheetState();
}

class _MdiIconPickerSheetState extends State<_MdiIconPickerSheet> {
  static final List<MapEntry<String, IconData>> _allEntries =
      kMdiIcons.entries.toList(growable: false);

  final TextEditingController _search = TextEditingController();
  late List<MapEntry<String, IconData>> _filtered;

  @override
  void initState() {
    super.initState();
    _filtered = _allEntries;
    _search.addListener(_applyFilter);
  }

  void _applyFilter() {
    final q = _search.text.trim().toLowerCase();
    if (q.isEmpty) {
      setState(() => _filtered = _allEntries);
      return;
    }
    setState(() {
      _filtered = _allEntries.where((e) {
        final key = e.key.toLowerCase();
        return key.contains(q) || _humanize(e.key).contains(q);
      }).toList(growable: false);
    });
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final height = MediaQuery.sizeOf(context).height * 0.78;
    final width = MediaQuery.sizeOf(context).width;
    final crossAxisCount = (width / 68).floor().clamp(5, 10);

    return SizedBox(
      height: height,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Choose icon', style: theme.textTheme.titleLarge),
                    const Spacer(),
                    Text(
                      '${_filtered.length} icons',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  autofocus: false,
                  decoration: InputDecoration(
                    hintText: 'Search Material Design Icons (e.g. book, run, mood)',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _search.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded),
                            onPressed: () => _search.clear(),
                          )
                        : null,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _filtered.isEmpty
                ? Center(
                    child: Text(
                      'No icons match "${_search.text}"',
                      style: theme.textTheme.bodyMedium,
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: crossAxisCount,
                      mainAxisSpacing: 8,
                      crossAxisSpacing: 8,
                    ),
                    itemCount: _filtered.length,
                    itemBuilder: (ctx, i) {
                      final entry = _filtered[i];
                      final isSelected = entry.key == widget.selectedKey;
                      return Tooltip(
                        message: _humanize(entry.key),
                        child: Material(
                          color: isSelected
                              ? ColorUtils.softTint(
                                  widget.accentColor,
                                  isDark: isDark,
                                )
                              : theme.colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => Navigator.pop(ctx, entry.key),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: isSelected
                                    ? Border.all(
                                        color: widget.accentColor,
                                        width: 1.8,
                                      )
                                    : null,
                              ),
                              child: Icon(
                                entry.value,
                                size: 24,
                                color: isSelected
                                    ? widget.accentColor
                                    : theme.colorScheme.onSurface,
                              ),
                            ),
                          ),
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
