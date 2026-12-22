import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';

/// Compact, unobtrusive global Library (`musicFolderId`) selector pill.
///
/// Renders `SizedBox.shrink()` whenever the active server has fewer than 2
/// music folders so single-library servers see zero visual clutter.
class MusicFolderFilterPill extends ConsumerWidget {
  const MusicFolderFilterPill({
    super.key,
    this.padding = EdgeInsets.zero,
  });

  final EdgeInsetsGeometry padding;

  static const String _allSentinel = '__all_music_folders__';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final folders =
        ref.watch(musicFoldersProvider).asData?.value ?? const <MusicFolder>[];
    if (folders.length < 2) {
      return const SizedBox.shrink();
    }

    final c = context.colors;
    final l10n = context.l10n;
    final selectedId = ref.watch(selectedMusicFolderIdProvider);
    MusicFolder? activeFolder;
    if (selectedId != null) {
      for (final f in folders) {
        if (f.id == selectedId) {
          activeFolder = f;
          break;
        }
      }
    }
    final isFiltered = activeFolder != null;
    final label = activeFolder != null
        ? (activeFolder.name.trim().isNotEmpty
              ? activeFolder.name.trim()
              : l10n.miscLibraryFolderFallback(activeFolder.id))
        : l10n.miscAllLibraries;

    return Padding(
      padding: padding,
      child: PopupMenuButton<String>(
        tooltip: l10n.miscFilterByMusicLibrary,
        initialValue: activeFolder?.id ?? _allSentinel,
        onSelected: (value) {
          final notifier = ref.read(selectedMusicFolderIdProvider.notifier);
          if (value == _allSentinel) {
            notifier.clear();
          } else {
            notifier.select(value);
          }
        },
        itemBuilder: (context) => [
          PopupMenuItem<String>(
            value: _allSentinel,
            child: Row(
              children: [
                Icon(
                  !isFiltered ? LucideIcons.check : LucideIcons.library,
                  size: 15,
                  color: !isFiltered ? c.accent : c.dim,
                ),
                const SizedBox(width: 10),
                Text(
                  l10n.miscAllLibraries,
                  style: TextStyle(
                    fontWeight: !isFiltered ? FontWeight.w600 : FontWeight.w400,
                    color: !isFiltered ? c.accent : c.text,
                  ),
                ),
              ],
            ),
          ),
          const PopupMenuDivider(height: 8),
          for (final folder in folders)
            PopupMenuItem<String>(
              value: folder.id,
              child: Row(
                children: [
                  Icon(
                    folder.id == activeFolder?.id
                        ? LucideIcons.check
                        : LucideIcons.folder,
                    size: 15,
                    color: folder.id == activeFolder?.id ? c.accent : c.dim,
                  ),
                  const SizedBox(width: 10),
                  Flexible(
                    child: Text(
                      folder.name.trim().isNotEmpty
                          ? folder.name.trim()
                          : l10n.miscLibraryFolderFallback(folder.id),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: folder.id == activeFolder?.id
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: folder.id == activeFolder?.id
                            ? c.accent
                            : c.text,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            color: isFiltered ? c.accentDim : c.elevated,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: isFiltered ? c.accentLine : c.line),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                LucideIcons.library,
                size: 14,
                color: isFiltered ? c.accent : c.dim,
              ),
              const SizedBox(width: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 160),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isFiltered ? c.accent : c.text,
                  ),
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                LucideIcons.chevronDown,
                size: 13,
                color: isFiltered ? c.accent : c.dim,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
