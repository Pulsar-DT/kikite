import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import 'playlist_dialogs.dart';

enum _RuleFieldKind { text, number, boolean, playlist }

class _RuleFieldSpec {
  const _RuleFieldSpec(this.key, this.label, this.kind, this.hint);
  final String key;
  final String label;
  final _RuleFieldKind kind;
  final String hint;
}

const List<_RuleFieldSpec> _kRuleFields = [
  _RuleFieldSpec('genre', 'Genre', _RuleFieldKind.text, 'e.g. Electronic'),
  _RuleFieldSpec('artist', 'Artist', _RuleFieldKind.text, 'e.g. Daft Punk'),
  _RuleFieldSpec('album', 'Album', _RuleFieldKind.text, 'e.g. Discovery'),
  _RuleFieldSpec('title', 'Title', _RuleFieldKind.text, 'e.g. One More Time'),
  _RuleFieldSpec('year', 'Year', _RuleFieldKind.number, 'e.g. 2001'),
  _RuleFieldSpec('playCount', 'Play Count', _RuleFieldKind.number, 'e.g. 5'),
  _RuleFieldSpec('rating', 'Rating (1–5)', _RuleFieldKind.number, 'e.g. 4'),
  _RuleFieldSpec('starred', 'Starred', _RuleFieldKind.boolean, ''),
  _RuleFieldSpec('neverPlayed', 'Never Played', _RuleFieldKind.boolean, ''),
  _RuleFieldSpec(
    'addedWithinDays',
    'Added Within Days',
    _RuleFieldKind.number,
    'e.g. 30',
  ),
  _RuleFieldSpec(
    'playedWithinDays',
    'Played Within Days',
    _RuleFieldKind.number,
    'e.g. 90',
  ),
  _RuleFieldSpec('bpm', 'BPM', _RuleFieldKind.number, 'e.g. 120'),
  _RuleFieldSpec('energy', 'Energy (0–1)', _RuleFieldKind.number, 'e.g. 0.7'),
  _RuleFieldSpec(
    'brightness',
    'Brightness (0–1)',
    _RuleFieldKind.number,
    'e.g. 0.5',
  ),
  _RuleFieldSpec('duration', 'Duration (sec)', _RuleFieldKind.number, 'e.g. 240'),
  _RuleFieldSpec('mood', 'Mood', _RuleFieldKind.text, 'e.g. Chill'),
  _RuleFieldSpec('label', 'Record Label', _RuleFieldKind.text, 'e.g. Warp'),
  _RuleFieldSpec('format', 'Audio Format', _RuleFieldKind.text, 'e.g. flac'),
  _RuleFieldSpec('bitrate', 'Bitrate (kbps)', _RuleFieldKind.number, 'e.g. 320'),
  _RuleFieldSpec(
    'sampleRate',
    'Sample Rate (Hz)',
    _RuleFieldKind.number,
    'e.g. 44100',
  ),
  _RuleFieldSpec('bitDepth', 'Bit Depth', _RuleFieldKind.number, 'e.g. 24'),
  _RuleFieldSpec('lossless', 'Lossless', _RuleFieldKind.boolean, ''),
  _RuleFieldSpec('hasLyrics', 'Has Lyrics', _RuleFieldKind.boolean, ''),
  _RuleFieldSpec(
    'explicitStatus',
    'Explicit Status',
    _RuleFieldKind.text,
    'explicit / clean',
  ),
  _RuleFieldSpec('inPlaylist', 'In Playlist', _RuleFieldKind.playlist, 'Playlist ID'),
  _RuleFieldSpec(
    'notInPlaylist',
    'Not In Playlist',
    _RuleFieldKind.playlist,
    'Playlist ID',
  ),
  _RuleFieldSpec('libraryId', 'Library ID', _RuleFieldKind.number, 'e.g. 1'),
];

const Map<String, String> _kTextOps = {
  'contains': 'contains',
  'notContains': 'does not contain',
  'is': 'is',
  'isNot': 'is not',
  'startsWith': 'starts with',
  'endsWith': 'ends with',
};

const Map<String, String> _kNumberOps = {
  'gte': '>=',
  'gt': '>',
  'is': '=',
  'isNot': '!=',
  'lte': '<=',
  'lt': '<',
};

const Map<String, String> _kBoolOps = {
  'is': 'is',
};

const Map<String, String> _kPlaylistOps = {
  'is': 'is',
  'isNot': 'is not',
};

const Map<String, String> _kSortOptions = {
  'random': 'Random',
  'recently_added': 'Recently added',
  'most_played': 'Most played',
  'recently_played': 'Recently played',
  'title': 'Title (A-Z)',
  'artist': 'Artist (A-Z)',
  'year_desc': 'Year (newest)',
  'year_asc': 'Year (oldest)',
  'bpm_asc': 'BPM (slowest)',
  'bpm_desc': 'BPM (fastest)',
  'energy_desc': 'Energy (highest)',
  'duration_asc': 'Duration (shortest)',
  'duration_desc': 'Duration (longest)',
};

const Map<String, String> _kLegacySortMap = {
  'playCountDesc': 'most_played',
  'recentlyAdded': 'recently_added',
  'recentlyPlayed': 'recently_played',
  'yearDesc': 'year_desc',
  'yearAsc': 'year_asc',
  'titleAsc': 'title',
  'artistAsc': 'artist',
};

String _normalizeSortBy(String? raw) {
  if (raw == null || raw.isEmpty) return 'random';
  final mapped = _kLegacySortMap[raw] ?? raw;
  return _kSortOptions.containsKey(mapped) ? mapped : 'random';
}

String _normalizeOp(String field, String op) {
  final normalized = switch (op) {
    'eq' => 'is',
    'neq' => 'isNot',
    _ => op,
  };
  final ops = _opsForField(field);
  return ops.containsKey(normalized) ? normalized : ops.keys.first;
}

_RuleFieldSpec _specForField(String field) => _kRuleFields.firstWhere(
  (f) => f.key == field,
  orElse: () => _kRuleFields.first,
);

Map<String, String> _opsForField(String field) => switch (_specForField(field).kind) {
  _RuleFieldKind.text => _kTextOps,
  _RuleFieldKind.number => _kNumberOps,
  _RuleFieldKind.boolean => _kBoolOps,
  _RuleFieldKind.playlist => _kPlaylistOps,
};

class _StarterTemplate {
  const _StarterTemplate({
    required this.label,
    required this.name,
    required this.match,
    required this.sortBy,
    required this.maxItems,
    required this.conditions,
  });

  final String label;
  final String name;
  final String match;
  final String sortBy;
  final int maxItems;
  final List<SmartPlaylistCondition> conditions;
}

const List<_StarterTemplate> _kStarterTemplates = [
  _StarterTemplate(
    label: 'Unplayed Favorites',
    name: 'Unplayed Favorites',
    match: 'all',
    sortBy: 'random',
    maxItems: 50,
    conditions: [
      SmartPlaylistCondition(field: 'starred', op: 'is', value: true),
      SmartPlaylistCondition(field: 'neverPlayed', op: 'is', value: true),
    ],
  ),
  _StarterTemplate(
    label: 'Recently Added',
    name: 'Recently Added',
    match: 'all',
    sortBy: 'recently_added',
    maxItems: 100,
    conditions: [
      SmartPlaylistCondition(field: 'addedWithinDays', op: 'lte', value: 30),
    ],
  ),
  _StarterTemplate(
    label: 'Lossless Only',
    name: 'Lossless Only',
    match: 'all',
    sortBy: 'recently_added',
    maxItems: 100,
    conditions: [
      SmartPlaylistCondition(field: 'lossless', op: 'is', value: true),
    ],
  ),
  _StarterTemplate(
    label: 'High Energy',
    name: 'High Energy',
    match: 'all',
    sortBy: 'energy_desc',
    maxItems: 50,
    conditions: [
      SmartPlaylistCondition(field: 'energy', op: 'gte', value: 0.7),
    ],
  ),
  _StarterTemplate(
    label: 'Forgotten Gems',
    name: 'Forgotten Gems',
    match: 'all',
    sortBy: 'most_played',
    maxItems: 50,
    conditions: [
      SmartPlaylistCondition(field: 'playCount', op: 'gte', value: 1),
      SmartPlaylistCondition(field: 'playedWithinDays', op: 'gt', value: 90),
    ],
  ),
];

class _EditableCondition {
  _EditableCondition({
    required this.field,
    required this.op,
    String initialText = '',
    this.boolValue = true,
  }) : controller = TextEditingController(text: initialText);

  String field;
  String op;
  bool boolValue;
  final TextEditingController controller;

  void dispose() => controller.dispose();
}

/// Opens the Smart Playlist rule builder dialog and persists via `/rest/onzoku/smartPlaylist`.
Future<SmartPlaylist?> showSmartPlaylistDialog(
  BuildContext context,
  WidgetRef ref, {
  SmartPlaylist? existing,
}) async {
  final client = ref.read(subsonicClientProvider);
  if (client == null) return null;

  final draft = await showDialog<SmartPlaylist>(
    context: context,
    builder: (_) => _SmartPlaylistDialog(existing: existing),
  );
  if (draft == null) return null;

  try {
    final saved = await client.saveSmartPlaylist(draft);
    if (context.mounted) {
      invalidatePlaylistCaches(ref, playlistId: saved.id);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? 'Created smart playlist "${saved.name}"'
                : 'Updated smart playlist "${saved.name}"',
          ),
        ),
      );
    }
    return saved;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save smart playlist: ${e.message}')),
      );
    }
    return null;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save smart playlist: $e')),
      );
    }
    return null;
  }
}

class _SmartPlaylistDialog extends ConsumerStatefulWidget {
  const _SmartPlaylistDialog({this.existing});

  final SmartPlaylist? existing;

  @override
  ConsumerState<_SmartPlaylistDialog> createState() =>
      _SmartPlaylistDialogState();
}

class _SmartPlaylistDialogState extends ConsumerState<_SmartPlaylistDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _commentCtrl;
  late final TextEditingController _maxItemsCtrl;
  late String _match;
  late String _sortBy;
  late bool _isPublic;
  late final List<_EditableCondition> _rows;
  String? _validationError;

  Timer? _previewDebounce;
  bool _previewLoading = false;
  SmartPlaylistPreview? _preview;
  String? _previewError;
  int _previewGeneration = 0;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    _nameCtrl = TextEditingController(text: ex?.name ?? '');
    _commentCtrl = TextEditingController(text: ex?.comment ?? '');
    _maxItemsCtrl = TextEditingController(
      text: (ex?.maxItems ?? 50).toString(),
    );
    _match = ex?.rules.match == 'any' ? 'any' : 'all';
    _sortBy = _normalizeSortBy(ex?.sortBy);
    _isPublic = ex?.public ?? false;

    if (ex != null && ex.rules.conditions.isNotEmpty) {
      _rows = [
        for (final cond in ex.rules.conditions)
          _EditableCondition(
            field: _specForField(cond.field).key,
            op: _normalizeOp(_specForField(cond.field).key, cond.op),
            initialText: cond.value == null ? '' : cond.value.toString(),
            boolValue: cond.value == true ||
                cond.value?.toString().toLowerCase() == 'true',
          ),
      ];
    } else {
      _rows = [
        _EditableCondition(
          field: 'genre',
          op: 'contains',
        ),
      ];
    }

    _schedulePreview(immediate: ex != null);
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _nameCtrl.dispose();
    _commentCtrl.dispose();
    _maxItemsCtrl.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  SmartPlaylistRules? _buildValidRulesOrNull({bool setErrors = false}) {
    final conditions = <SmartPlaylistCondition>[];
    for (final row in _rows) {
      final spec = _specForField(row.field);
      if (spec.kind == _RuleFieldKind.boolean) {
        conditions.add(
          SmartPlaylistCondition(
            field: row.field,
            op: row.op,
            value: row.boolValue,
          ),
        );
      } else if (spec.kind == _RuleFieldKind.number) {
        final raw = row.controller.text.trim();
        final parsed = num.tryParse(raw);
        if (parsed == null) {
          if (setErrors) {
            setState(
              () => _validationError =
                  'Enter a valid number for "${spec.label}".',
            );
          }
          return null;
        }
        conditions.add(
          SmartPlaylistCondition(
            field: row.field,
            op: row.op,
            value: parsed,
          ),
        );
      } else {
        final raw = row.controller.text.trim();
        if (raw.isEmpty) {
          if (setErrors) {
            setState(
              () => _validationError = 'Enter a value for "${spec.label}".',
            );
          }
          return null;
        }
        conditions.add(
          SmartPlaylistCondition(
            field: row.field,
            op: row.op,
            value: raw,
          ),
        );
      }
    }
    return SmartPlaylistRules(match: _match, conditions: conditions);
  }

  void _schedulePreview({bool immediate = false}) {
    _previewDebounce?.cancel();
    final rules = _buildValidRulesOrNull();
    if (rules == null) {
      if (mounted && _previewLoading) {
        setState(() => _previewLoading = false);
      }
      return;
    }
    final delay = immediate
        ? const Duration(milliseconds: 50)
        : const Duration(milliseconds: 350);
    _previewDebounce = Timer(delay, () {
      unawaited(_runPreview(rules));
    });
  }

  Future<void> _runPreview(SmartPlaylistRules rules) async {
    final client = ref.read(subsonicClientProvider);
    if (client == null || !mounted) return;
    final gen = ++_previewGeneration;
    setState(() {
      _previewLoading = true;
      _previewError = null;
    });
    final maxItems = (int.tryParse(_maxItemsCtrl.text.trim()) ?? 50).clamp(
      1,
      5000,
    );
    try {
      final result = await client.previewSmartPlaylist(
        rules,
        sortBy: _sortBy,
        maxItems: maxItems,
        sampleLimit: 5,
      );
      if (!mounted || gen != _previewGeneration) return;
      setState(() {
        _previewLoading = false;
        _preview = result;
        _previewError = null;
      });
    } catch (e) {
      if (!mounted || gen != _previewGeneration) return;
      setState(() {
        _previewLoading = false;
        _previewError = '$e';
      });
    }
  }

  void _applyTemplate(_StarterTemplate tpl) {
    final oldRows = List<_EditableCondition>.from(_rows);
    setState(() {
      if (_nameCtrl.text.trim().isEmpty ||
          _kStarterTemplates.any((t) => t.name == _nameCtrl.text.trim())) {
        _nameCtrl.text = tpl.name;
      }
      _match = tpl.match;
      _sortBy = tpl.sortBy;
      _maxItemsCtrl.text = tpl.maxItems.toString();
      _validationError = null;
      _rows
        ..clear()
        ..addAll([
          for (final cond in tpl.conditions)
            _EditableCondition(
              field: cond.field,
              op: _normalizeOp(cond.field, cond.op),
              initialText: cond.value == null ? '' : cond.value.toString(),
              boolValue: cond.value == true ||
                  cond.value?.toString().toLowerCase() == 'true',
            ),
        ]);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final r in oldRows) {
        r.dispose();
      }
    });
    _schedulePreview(immediate: true);
  }

  void _addRow() {
    setState(() {
      _rows.add(_EditableCondition(field: 'genre', op: 'contains'));
    });
    _schedulePreview();
  }

  void _removeRow(int index) {
    if (_rows.length <= 1) return;
    final removed = _rows[index];
    setState(() {
      _rows.removeAt(index);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removed.dispose();
    });
    _schedulePreview();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _validationError = 'Please enter a playlist name.');
      return;
    }

    final rules = _buildValidRulesOrNull(setErrors: true);
    if (rules == null) return;

    final maxItems = (int.tryParse(_maxItemsCtrl.text.trim()) ?? 50).clamp(
      1,
      5000,
    );
    Navigator.of(context).pop(
      SmartPlaylist(
        id: widget.existing?.id ?? '',
        name: name,
        comment: _commentCtrl.text.trim(),
        public: _isPublic,
        rules: rules,
        sortBy: _sortBy,
        maxItems: maxItems,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final regularPlaylists = ref
        .watch(playlistsProvider)
        .asData
        ?.value
        .where((p) => !p.id.startsWith('smart:'))
        .toList(growable: false) ??
        const <Playlist>[];

    return AlertDialog(
      title: Row(
        children: [
          Icon(LucideIcons.sparkles, size: 20, color: c.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              widget.existing == null
                  ? 'New Smart Playlist'
                  : 'Edit Smart Playlist',
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 580,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.existing == null) ...[
                SizedBox(
                  height: 34,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        Text(
                          'Templates:',
                          style: TextStyle(
                            color: c.dim,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        for (final tpl in _kStarterTemplates)
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: ActionChip(
                              label: Text(
                                tpl.label,
                                style: const TextStyle(fontSize: 11.5),
                              ),
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onPressed: () => _applyTemplate(tpl),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppTokens.spaceSm),
              ],
              TextField(
                controller: _nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Name',
                  hintText: 'e.g. Late Night Favorites',
                ),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              TextField(
                controller: _commentCtrl,
                decoration: const InputDecoration(
                  labelText: 'Description (optional)',
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'Match',
                    style: TextStyle(
                      color: c.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  ChoiceChip(
                    label: const Text('All rules'),
                    selected: _match == 'all',
                    onSelected: (_) {
                      setState(() => _match = 'all');
                      _schedulePreview();
                    },
                  ),
                  ChoiceChip(
                    label: const Text('Any rule'),
                    selected: _match == 'any',
                    onSelected: (_) {
                      setState(() => _match = 'any');
                      _schedulePreview();
                    },
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceMd),
              for (var i = 0; i < _rows.length; i++) ...[
                _buildRuleRow(context, i, regularPlaylists),
                const SizedBox(height: AppTokens.spaceSm),
              ],
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _addRow,
                  icon: const Icon(LucideIcons.plus, size: 15),
                  label: const Text('Add rule'),
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              LayoutBuilder(
                builder: (context, constraints) {
                  final sortField = InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Sort by',
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                    ),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        value: _sortBy,
                        isDense: true,
                        isExpanded: true,
                        items: [
                          for (final e in _kSortOptions.entries)
                            DropdownMenuItem(
                              value: e.key,
                              child: Text(
                                e.value,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setState(() => _sortBy = val);
                            _schedulePreview();
                          }
                        },
                      ),
                    ),
                  );
                  final maxItemsField = TextField(
                    controller: _maxItemsCtrl,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => _schedulePreview(),
                    decoration: const InputDecoration(labelText: 'Max items'),
                  );
                  if (constraints.maxWidth < 360) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        sortField,
                        const SizedBox(height: AppTokens.spaceSm),
                        maxItemsField,
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(flex: 2, child: sortField),
                      const SizedBox(width: AppTokens.spaceMd),
                      Expanded(child: maxItemsField),
                    ],
                  );
                },
              ),
              const SizedBox(height: AppTokens.spaceSm),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Public playlist'),
                value: _isPublic,
                onChanged: (v) => setState(() => _isPublic = v),
              ),
              _buildPreviewCard(c),
              if (_validationError != null) ...[
                const SizedBox(height: AppTokens.spaceSm),
                Text(
                  _validationError!,
                  style: TextStyle(color: c.err, fontSize: 12.5),
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(widget.existing == null ? 'Create' : 'Save'),
        ),
      ],
    );
  }

  Widget _buildPreviewCard(AppColors c) {
    final preview = _preview;
    if (!_previewLoading && preview == null && _previewError == null) {
      return const SizedBox.shrink();
    }
    return Container(
      margin: const EdgeInsets.only(top: AppTokens.spaceSm),
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.card,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(LucideIcons.eye, size: 14, color: c.accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _previewLoading
                      ? 'Previewing matching tracks…'
                      : preview != null
                      ? 'Live preview: ${preview.totalCount} matching ${preview.totalCount == 1 ? 'track' : 'tracks'}'
                      : 'Preview unavailable',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: _previewError != null && preview == null
                        ? c.dim
                        : c.text,
                  ),
                ),
              ),
            ],
          ),
          if (_previewLoading)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: LinearProgressIndicator(minHeight: 2),
            ),
          if (preview != null && preview.sampleTracks.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final t in preview.sampleTracks.take(4))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Text(
                  '• ${t.title} — ${t.formattedArtist}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 11.5, color: c.dim),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _buildRuleRow(
    BuildContext context,
    int index,
    List<Playlist> regularPlaylists,
  ) {
    final c = context.colors;
    final row = _rows[index];
    final spec = _specForField(row.field);
    final ops = _opsForField(row.field);
    if (!ops.containsKey(row.op)) {
      row.op = ops.keys.first;
    }

    return Container(
      key: ObjectKey(row),
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.elevated,
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.line),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final narrow = constraints.maxWidth < 340;
          final fieldWidth = narrow ? constraints.maxWidth : 158.0;
          final opWidth = narrow ? constraints.maxWidth : 136.0;
          final valWidth = narrow
              ? (constraints.maxWidth - 44).clamp(120.0, 260.0)
              : 170.0;

          Widget valueWidget;
          if (spec.kind == _RuleFieldKind.boolean) {
            valueWidget = SizedBox(
              width: narrow ? valWidth : 112,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Value',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<bool>(
                    value: row.boolValue,
                    isDense: true,
                    isExpanded: true,
                    items: const [
                      DropdownMenuItem(value: true, child: Text('Yes')),
                      DropdownMenuItem(value: false, child: Text('No')),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => row.boolValue = val);
                        _schedulePreview();
                      }
                    },
                  ),
                ),
              ),
            );
          } else if (spec.kind == _RuleFieldKind.playlist &&
              regularPlaylists.isNotEmpty) {
            final currentId = row.controller.text.trim();
            final matched = regularPlaylists.any((p) => p.id == currentId);
            final selectedId = matched ? currentId : regularPlaylists.first.id;
            if (!matched && row.controller.text.isEmpty) {
              row.controller.text = selectedId;
            }
            valueWidget = SizedBox(
              width: valWidth,
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Playlist',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: selectedId,
                    isDense: true,
                    isExpanded: true,
                    items: [
                      for (final pl in regularPlaylists)
                        DropdownMenuItem(
                          value: pl.id,
                          child: Text(pl.name, overflow: TextOverflow.ellipsis),
                        ),
                    ],
                    onChanged: (val) {
                      if (val != null) {
                        setState(() => row.controller.text = val);
                        _schedulePreview();
                      }
                    },
                  ),
                ),
              ),
            );
          } else {
            valueWidget = SizedBox(
              width: valWidth,
              child: TextField(
                controller: row.controller,
                keyboardType: spec.kind == _RuleFieldKind.number
                    ? const TextInputType.numberWithOptions(decimal: true)
                    : TextInputType.text,
                onChanged: (_) => _schedulePreview(),
                decoration: InputDecoration(
                  labelText: 'Value',
                  hintText: spec.hint,
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 11,
                  ),
                ),
              ),
            );
          }

          return Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              SizedBox(
                width: fieldWidth,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Field',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: row.field,
                      isDense: true,
                      isExpanded: true,
                      items: [
                        for (final f in _kRuleFields)
                          DropdownMenuItem(
                            value: f.key,
                            child: Text(
                              f.label,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (val) {
                        if (val == null) return;
                        setState(() {
                          row.field = val;
                          final nextSpec = _specForField(val);
                          final nextOps = _opsForField(val);
                          if (!nextOps.containsKey(row.op)) {
                            row.op = nextOps.keys.first;
                          }
                          if (nextSpec.kind == _RuleFieldKind.playlist &&
                              regularPlaylists.isNotEmpty &&
                              !regularPlaylists.any(
                                (p) => p.id == row.controller.text.trim(),
                              )) {
                            row.controller.text = regularPlaylists.first.id;
                          }
                          _validationError = null;
                        });
                        _schedulePreview();
                      },
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: opWidth,
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Operator',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: row.op,
                      isDense: true,
                      isExpanded: true,
                      items: [
                        for (final e in ops.entries)
                          DropdownMenuItem(
                            value: e.key,
                            child: Text(
                              e.value,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => row.op = val);
                          _schedulePreview();
                        }
                      },
                    ),
                  ),
                ),
              ),
              valueWidget,
              IconButton(
                tooltip: 'Remove rule',
                onPressed: _rows.length > 1 ? () => _removeRow(index) : null,
                icon: Icon(
                  LucideIcons.trash2,
                  size: 16,
                  color: _rows.length > 1 ? c.dim : c.faint,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
