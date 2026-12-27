import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../../core/state/app_state.dart';
import '../../core/theme/color_utils.dart';
import '../../core/theme/grove_theme.dart';
import '../../core/widgets/color_wheel_dialog.dart';

/// Visual theme specification for the Pomodoro screen (default strictly B/W/G).
class PomodoroThemeSpec {
  const PomodoroThemeSpec({
    required this.id,
    required this.name,
    required this.bgColor,
    required this.cardColor,
    required this.buttonColor,
    required this.fontColor,
    required this.mutedColor,
    required this.borderColor,
    required this.seamColor,
    required this.phoenixColor,
    this.isImage = false,
  });

  final String id;
  final String name;
  final Color bgColor;
  final Color cardColor;
  final Color buttonColor;
  final Color fontColor;
  final Color mutedColor;
  final Color borderColor;
  final Color seamColor;
  final Color phoenixColor;
  final bool isImage;

  static const PomodoroThemeSpec monochrome = PomodoroThemeSpec(
    id: 'monochrome',
    name: 'Monochrome',
    bgColor: GroveTheme.pomoBlack,
    cardColor: GroveTheme.pomoCardDark,
    buttonColor: GroveTheme.pomoCardLight,
    fontColor: GroveTheme.pomoDigit,
    mutedColor: GroveTheme.pomoGrey,
    borderColor: GroveTheme.pomoBorder,
    seamColor: GroveTheme.pomoBlack,
    phoenixColor: GroveTheme.pomoGrey,
  );

  static const List<PomodoroThemeSpec> presets = [
    monochrome,
    PomodoroThemeSpec(
      id: 'forest',
      name: 'Quiet Green',
      bgColor: Color(0xFF0E1D14),
      cardColor: Color(0xFF1F3D2B),
      buttonColor: Color(0xFF284D37),
      fontColor: Color(0xFFF5EBD5),
      mutedColor: Color(0xFFCDB993),
      borderColor: Color(0xFF335C44),
      seamColor: Color(0xFF0E1D14),
      phoenixColor: Color(0xFFF5EBD5),
    ),
    PomodoroThemeSpec(
      id: 'sand',
      name: 'Warm Sand',
      bgColor: Color(0xFFDFD2B8),
      cardColor: Color(0xFFF5EBD5),
      buttonColor: Color(0xFFCDB993),
      fontColor: Color(0xFF1F3D2B),
      mutedColor: Color(0xFF4F6457),
      borderColor: Color(0xFFC5B18B),
      seamColor: Color(0xFFDFD2B8),
      phoenixColor: Color(0xFF1F3D2B),
    ),
    PomodoroThemeSpec(
      id: 'midnight',
      name: 'Midnight Slate',
      bgColor: Color(0xFF0B1220),
      cardColor: Color(0xFF152036),
      buttonColor: Color(0xFF1E2D4A),
      fontColor: Color(0xFFE3ECFA),
      mutedColor: Color(0xFF8EA3C7),
      borderColor: Color(0xFF2A3D61),
      seamColor: Color(0xFF0B1220),
      phoenixColor: Color(0xFFE3ECFA),
    ),
    PomodoroThemeSpec(
      id: 'ember',
      name: 'Dusk Ember',
      bgColor: Color(0xFF1A100D),
      cardColor: Color(0xFF2A1914),
      buttonColor: Color(0xFF3A231C),
      fontColor: Color(0xFFF6DFCA),
      mutedColor: Color(0xFFD9956A),
      borderColor: Color(0xFF4A2D24),
      seamColor: Color(0xFF1A100D),
      phoenixColor: Color(0xFFF6DFCA),
    ),
    PomodoroThemeSpec(
      id: 'paper',
      name: 'Crisp Paper',
      bgColor: Color(0xFFECECEC),
      cardColor: Color(0xFFFFFFFF),
      buttonColor: Color(0xFFDADADA),
      fontColor: Color(0xFF151515),
      mutedColor: Color(0xFF5D5D5D),
      borderColor: Color(0xFFCFCFCF),
      seamColor: Color(0xFFECECEC),
      phoenixColor: Color(0xFF151515),
    ),
  ];

  static PomodoroThemeSpec resolve(AppState state) {
    final override = state.pomoFontColorOverride != null
        ? Color(state.pomoFontColorOverride!)
        : null;

    if (state.pomoThemeId == 'custom_image' &&
        state.pomoCustomImagePath != null &&
        File(state.pomoCustomImagePath!).existsSync()) {
      final baseFont = override ?? Color(state.pomoAutoFontColor);
      final isLightFont = baseFont.computeLuminance() > 0.5;
      return PomodoroThemeSpec(
        id: 'custom_image',
        name: 'Custom Image',
        bgColor: isLightFont ? const Color(0xFF0E1010) : const Color(0xFFF0EEEA),
        cardColor: (isLightFont ? Colors.black : Colors.white)
            .withValues(alpha: 0.44),
        buttonColor: (isLightFont ? Colors.black : Colors.white)
            .withValues(alpha: 0.42),
        fontColor: baseFont,
        mutedColor: baseFont.withValues(alpha: 0.78),
        borderColor: baseFont.withValues(alpha: 0.24),
        seamColor: Colors.black.withValues(alpha: 0.36),
        phoenixColor: baseFont,
        isImage: true,
      );
    }

    final preset = presets.firstWhere(
      (t) => t.id == state.pomoThemeId,
      orElse: () => monochrome,
    );
    if (override == null) return preset;
    return PomodoroThemeSpec(
      id: preset.id,
      name: preset.name,
      bgColor: preset.bgColor,
      cardColor: preset.cardColor,
      buttonColor: preset.buttonColor,
      fontColor: override,
      mutedColor: override.withValues(alpha: 0.72),
      borderColor: preset.borderColor,
      seamColor: preset.seamColor,
      phoenixColor: preset.id == 'monochrome' ? GroveTheme.pomoGrey : override,
    );
  }

  /// Samples the image bytes at 32x32 and chooses a high-contrast readable font
  /// colour automatically based on average image luminance.
  static Future<Color> pickReadableColorFromImage(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(
        bytes,
        targetWidth: 32,
        targetHeight: 32,
      );
      final frame = await codec.getNextFrame();
      final data = await frame.image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      );
      frame.image.dispose();
      if (data == null || data.lengthInBytes < 4) {
        return const Color(0xFFF5F5F5);
      }
      double sumLum = 0;
      final pixelCount = data.lengthInBytes ~/ 4;
      for (int i = 0; i < data.lengthInBytes; i += 4) {
        final r = data.getUint8(i);
        final g = data.getUint8(i + 1);
        final b = data.getUint8(i + 2);
        sumLum += Color.fromARGB(255, r, g, b).computeLuminance();
      }
      final avgLum = sumLum / pixelCount;
      // Pick dark ink on bright photos, crisp off-white on dark photos.
      return avgLum > 0.52 ? const Color(0xFF141816) : const Color(0xFFF6F2E9);
    } catch (_) {
      return const Color(0xFFF6F2E9);
    }
  }

  /// Opens the Pomodoro theme picker sheet (presets, image upload, colour override).
  static Future<void> showThemeSheet(BuildContext context, AppState state) async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (ctx) {
        final active = resolve(state);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Pomodoro theme',
                  style: Theme.of(ctx).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: presets.map((spec) {
                    final selected = state.pomoThemeId == spec.id;
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () async {
                        await state.setPomodoroTheme(
                          themeId: spec.id,
                          clearCustomImage: true,
                          clearFontOverride: true,
                        );
                        if (ctx.mounted) Navigator.pop(ctx);
                      },
                      child: Container(
                        width: 102,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: spec.cardColor,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: selected
                                ? Theme.of(ctx).colorScheme.primary
                                : spec.borderColor,
                            width: selected ? 2.2 : 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '25:00',
                              style: TextStyle(
                                color: spec.fontColor,
                                fontWeight: FontWeight.w900,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              spec.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: spec.mutedColor,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.tonalIcon(
                    onPressed: () async {
                      final files = await FilePicker.pickFiles(
                        type: FileType.image,
                        dialogTitle: 'Choose Pomodoro background image',
                      );
                      if (files.isEmpty || files.first.path == null) return;
                      final source = File(files.first.path!);
                      final bytes = await source.readAsBytes();
                      final autoColor = await pickReadableColorFromImage(bytes);

                      final dir = await getApplicationDocumentsDirectory();
                      final saved = File(
                        p.join(dir.path, 'pomodoro_bg${p.extension(source.path)}'),
                      );
                      await saved.writeAsBytes(bytes);

                      await state.setPomodoroTheme(
                        themeId: 'custom_image',
                        customImagePath: saved.path,
                        autoFontColor: autoColor.toARGB32(),
                        clearFontOverride: true,
                      );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    icon: const Icon(Icons.image_outlined),
                    label: const Text('Upload background image'),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final picked = await showColorWheelDialog(
                            ctx,
                            initialColor: active.fontColor,
                            title: 'Override font colour',
                          );
                          if (picked != null) {
                            await state.setPomodoroTheme(
                              themeId: state.pomoThemeId,
                              fontOverride: picked.toARGB32(),
                            );
                          }
                        },
                        icon: Container(
                          width: 14,
                          height: 14,
                          decoration: BoxDecoration(
                            color: active.fontColor,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: ColorUtils.readableOn(active.fontColor),
                            ),
                          ),
                        ),
                        label: const Text('Font colour'),
                      ),
                    ),
                    if (state.pomoFontColorOverride != null) ...[
                      const SizedBox(width: 8),
                      TextButton(
                        onPressed: () => state.setPomodoroTheme(
                          themeId: state.pomoThemeId,
                          clearFontOverride: true,
                        ),
                        child: const Text('Auto'),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
