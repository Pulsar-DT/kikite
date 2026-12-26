import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/api/subsonic_models.dart';
import '../../core/theme/tokens.dart';
import '../../l10n/l10n.dart';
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

  factory _EditableCondition.fromModel(SmartPlaylistCondition cond) {
    final key = _specForField(cond.field).key;
    return _EditableCondition(
      field: key,
      op: _normalizeOp(key, cond.op),
      initialText: cond.value == null ? '' : cond.value.toString(),
      boolValue: cond.value == true ||
          cond.value?.toString().toLowerCase() == 'true',
    );
  }

  String field;
  String op;
  bool boolValue;
  final TextEditingController controller;

  void dispose() => controller.dispose();
}

class _EditableRuleGroup {
  _EditableRuleGroup({
    this.match = 'all',
    List<_EditableCondition>? rows,
    List<_EditableRuleGroup>? groups,
  }) : rows = rows ?? [],
       groups = groups ?? [];

  factory _EditableRuleGroup.fromModel(SmartPlaylistRules model) =>
      _EditableRuleGroup(
        match: model.match == 'any' ? 'any' : 'all',
        rows: [
          for (final cond in model.conditions)
            _EditableCondition.fromModel(cond),
        ],
        groups: [
          for (final g in model.groups) _EditableRuleGroup.fromModel(g),
        ],
      );

  String match;
  final List<_EditableCondition> rows;
  final List<_EditableRuleGroup> groups;

  void dispose() {
    for (final r in rows) {
      r.dispose();
    }
    for (final g in groups) {
      g.dispose();
    }
  }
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
      final cachePlaylistId = saved.id.startsWith('smart:')
          ? saved.id
          : 'smart:${saved.id}';
      invalidatePlaylistCaches(ref, playlistId: cachePlaylistId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            existing == null
                ? context.l10n.brwCreatedSmartPlaylist(saved.name)
                : context.l10n.brwUpdatedSmartPlaylist(saved.name),
          ),
        ),
      );
    }
    return saved;
  } on SubsonicException catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.brwFailedSaveSmartPlaylist(e.message)),
        ),
      );
    }
    return null;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.brwFailedSaveSmartPlaylist('$e'))),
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
  static const int _maxUiGroupDepth = 4;

  late final TextEditingController _nameCtrl;
  late final TextEditingController _commentCtrl;
  late final TextEditingController _maxItemsCtrl;
  late String _sortBy;
  late bool _isPublic;
  late _EditableRuleGroup _rootGroup;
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
    _sortBy = _normalizeSortBy(ex?.sortBy);
    _isPublic = ex?.public ?? false;

    if (ex != null &&
        (ex.rules.conditions.isNotEmpty || ex.rules.groups.isNotEmpty)) {
      _rootGroup = _EditableRuleGroup.fromModel(ex.rules);
    } else {
      _rootGroup = _EditableRuleGroup(
        match: ex?.rules.match == 'any' ? 'any' : 'all',
        rows: [
          _EditableCondition(
            field: 'genre',
            op: 'contains',
          ),
        ],
      );
    }

    _schedulePreview(immediate: ex != null);
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _nameCtrl.dispose();
    _commentCtrl.dispose();
    _maxItemsCtrl.dispose();
    _rootGroup.dispose();
    super.dispose();
  }

  SmartPlaylistRules? _buildGroupRulesOrNull(
    _EditableRuleGroup group, {
    bool setErrors = false,
  }) {
    final conditions = <SmartPlaylistCondition>[];
    for (final row in group.rows) {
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
            final l10n = context.l10n;
            setState(
              () => _validationError = l10n.brwEnterValidNumberFor(
                _ruleFieldLabel(l10n, spec),
              ),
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
            final l10n = context.l10n;
            setState(
              () => _validationError = l10n.brwEnterValueFor(
                _ruleFieldLabel(l10n, spec),
              ),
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
    final nestedGroups = <SmartPlaylistRules>[];
    for (final child in group.groups) {
      final builtChild = _buildGroupRulesOrNull(child, setErrors: setErrors);
      if (builtChild == null) return null;
      if (builtChild.conditions.isNotEmpty || builtChild.groups.isNotEmpty) {
        nestedGroups.add(builtChild);
      }
    }
    return SmartPlaylistRules(
      match: group.match,
      conditions: conditions,
      groups: nestedGroups,
    );
  }

  SmartPlaylistRules? _buildValidRulesOrNull({bool setErrors = false}) =>
      _buildGroupRulesOrNull(_rootGroup, setErrors: setErrors);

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
    final l10n = context.l10n;
    final oldRoot = _rootGroup;
    final currentName = _nameCtrl.text.trim();
    final isDefaultTemplateName = _kStarterTemplates.any(
      (t) => t.name == currentName || _templateLabel(l10n, t) == currentName,
    );
    setState(() {
      if (currentName.isEmpty || isDefaultTemplateName) {
        _nameCtrl.text = _templateLabel(l10n, tpl);
      }
      _sortBy = tpl.sortBy;
      _maxItemsCtrl.text = tpl.maxItems.toString();
      _validationError = null;
      _rootGroup = _EditableRuleGroup(
        match: tpl.match,
        rows: [
          for (final cond in tpl.conditions)
            _EditableCondition.fromModel(cond),
        ],
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      oldRoot.dispose();
    });
    _schedulePreview(immediate: true);
  }

  void _addRow(_EditableRuleGroup group) {
    setState(() {
      group.rows.add(_EditableCondition(field: 'genre', op: 'contains'));
    });
    _schedulePreview();
  }

  void _removeRow(_EditableRuleGroup group, int index) {
    final isRoot = identical(group, _rootGroup);
    if (isRoot && group.rows.length <= 1 && group.groups.isEmpty) return;
    final removed = group.rows[index];
    setState(() {
      group.rows.removeAt(index);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removed.dispose();
    });
    _schedulePreview();
  }

  void _addNestedGroup(_EditableRuleGroup parent) {
    setState(() {
      parent.groups.add(
        _EditableRuleGroup(
          match: parent.match == 'all' ? 'any' : 'all',
          rows: [_EditableCondition(field: 'genre', op: 'contains')],
        ),
      );
    });
    _schedulePreview();
  }

  void _removeNestedGroup(_EditableRuleGroup parent, int index) {
    final removed = parent.groups[index];
    setState(() {
      parent.groups.removeAt(index);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removed.dispose();
    });
    _schedulePreview();
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _validationError = context.l10n.brwPleaseEnterPlaylistName);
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

  String _sortOptionLabel(
    AppLocalizations l10n,
    String key,
    String fallback,
  ) => switch (key) {
    'random' => l10n.brwSortRandom,
    'recently_added' => l10n.homeRecentlyAdded,
    'most_played' => l10n.homeMostPlayed,
    'recently_played' => l10n.homeRecentlyPlayed,
    'title' => l10n.brwSortTitleAz,
    'artist' => l10n.brwSortArtistAz,
    'year_desc' => l10n.brwSortYearNewest,
    'year_asc' => l10n.brwSortYearOldest,
    'bpm_asc' => l10n.brwSortBpmSlowest,
    'bpm_desc' => l10n.brwSortBpmFastest,
    'energy_desc' => l10n.brwSortEnergyHighest,
    'duration_asc' => l10n.brwSortDurationShortest,
    'duration_desc' => l10n.brwSortDurationLongest,
    _ => fallback,
  };

  String _operatorLabel(
    AppLocalizations l10n,
    String key,
    String fallback,
  ) => switch (key) {
    'contains' => l10n.brwOpContains,
    'notContains' => l10n.brwOpNotContains,
    'is' => fallback == '=' ? '=' : l10n.brwOpIs,
    'isNot' => fallback == '!=' ? '!=' : l10n.brwOpIsNot,
    'startsWith' => l10n.brwOpStartsWith,
    'endsWith' => l10n.brwOpEndsWith,
    _ => fallback,
  };

  String _templateLabel(AppLocalizations l10n, _StarterTemplate tpl) =>
      switch (tpl.name) {
        'Unplayed Favorites' => l10n.brwTemplateUnplayedFavorites,
        'Recently Added' => l10n.brwTemplateRecentlyAdded,
        'Lossless Only' => l10n.brwTemplateLosslessOnly,
        'High Energy' => l10n.brwTemplateHighEnergy,
        'Forgotten Gems' => l10n.brwTemplateForgottenGems,
        _ => tpl.label,
      };

  String _ruleFieldHint(AppLocalizations l10n, _RuleFieldSpec spec) {
    if (spec.hint.isEmpty) return '';
    if (spec.hint.startsWith('e.g. ')) {
      return l10n.brwHintExample(spec.hint.substring(5));
    }
    return switch (spec.hint) {
      'explicit / clean' => l10n.brwHintExplicitClean,
      'Playlist ID' => l10n.brwHintPlaylistId,
      _ => spec.hint,
    };
  }

  String _ruleFieldLabel(AppLocalizations l10n, _RuleFieldSpec spec) =>
      switch (spec.key) {
        'genre' => l10n.tagEditorGenre,
        'artist' => l10n.librarySortArtist,
        'album' => l10n.librarySortAlbum,
        'title' => l10n.librarySortTitle,
        'year' => l10n.librarySortYear,
        'playCount' => l10n.trackInfoPlayCount,
        'rating' => l10n.brwRuleFieldRating,
        'starred' => l10n.brwRuleFieldStarred,
        'neverPlayed' => l10n.brwRuleFieldNeverPlayed,
        'addedWithinDays' => l10n.brwRuleFieldAddedWithinDays,
        'playedWithinDays' => l10n.brwRuleFieldPlayedWithinDays,
        'bpm' => l10n.trackInfoBpm,
        'energy' => l10n.brwRuleFieldEnergy,
        'brightness' => l10n.brwRuleFieldBrightness,
        'duration' => l10n.brwRuleFieldDuration,
        'mood' => l10n.brwRuleFieldMood,
        'label' => l10n.brwRuleFieldRecordLabel,
        'format' => l10n.brwRuleFieldAudioFormat,
        'bitrate' => l10n.brwRuleFieldBitrate,
        'sampleRate' => l10n.brwRuleFieldSampleRate,
        'bitDepth' => l10n.brwRuleFieldBitDepth,
        'lossless' => l10n.brwRuleFieldLossless,
        'hasLyrics' => l10n.brwRuleFieldHasLyrics,
        'explicitStatus' => l10n.brwRuleFieldExplicitStatus,
        'inPlaylist' => l10n.brwRuleFieldInPlaylist,
        'notInPlaylist' => l10n.brwRuleFieldNotInPlaylist,
        'libraryId' => l10n.brwRuleFieldLibraryId,
        _ => spec.label,
      };

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    final l10n = context.l10n;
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
                  ? l10n.brwNewSmartPlaylist
                  : l10n.brwEditSmartPlaylist,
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
                          l10n.smartPlaylistTemplates,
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
                                _templateLabel(l10n, tpl),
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
                decoration: InputDecoration(
                  labelText: l10n.brwNameLabel,
                  hintText: l10n.brwHintSmartPlaylistName,
                ),
              ),
              const SizedBox(height: AppTokens.spaceSm),
              TextField(
                controller: _commentCtrl,
                decoration: InputDecoration(
                  labelText: l10n.playlistDescriptionOptional,
                ),
              ),
              const SizedBox(height: AppTokens.spaceMd),
              _buildRuleGroupSection(
                context,
                _rootGroup,
                regularPlaylists,
                depth: 0,
              ),
              const SizedBox(height: AppTokens.spaceMd),
              LayoutBuilder(
                builder: (context, constraints) {
                  final sortField = InputDecorator(
                    decoration: InputDecoration(
                      labelText: l10n.librarySortBy,
                      contentPadding: const EdgeInsets.symmetric(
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
                                _sortOptionLabel(l10n, e.key, e.value),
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
                    decoration: InputDecoration(
                      labelText: l10n.smartPlaylistMaxItems,
                    ),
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
                title: Text(l10n.playlistPublic),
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
          child: Text(l10n.commonCancel),
        ),
        FilledButton(
          onPressed: _submit,
          child: Text(
            widget.existing == null ? l10n.commonCreate : l10n.commonSave,
          ),
        ),
      ],
    );
  }

  Widget _buildPreviewCard(AppColors c) {
    final l10n = context.l10n;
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
                      ? l10n.brwPreviewingMatchingTracks
                      : preview != null
                      ? l10n.brwLivePreviewMatchingTracks(preview.totalCount)
                      : l10n.brwPreviewUnavailable,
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

  Widget _buildRuleGroupSection(
    BuildContext context,
    _EditableRuleGroup group,
    List<Playlist> regularPlaylists, {
    required int depth,
    VoidCallback? onRemoveGroup,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final isRoot = depth == 0;
    final canRemoveRow =
        !isRoot || group.rows.length > 1 || group.groups.isNotEmpty;

    final body = Column(
      key: ObjectKey(group),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    isRoot ? l10n.brwMatch : l10n.brwNestedGroupMatch,
                    style: TextStyle(
                      color: isRoot ? c.text : c.accent,
                      fontSize: isRoot ? 13.5 : 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  ChoiceChip(
                    label: Text(l10n.smartPlaylistAllAnd),
                    visualDensity: VisualDensity.compact,
                    selected: group.match == 'all',
                    onSelected: (_) {
                      setState(() => group.match = 'all');
                      _schedulePreview();
                    },
                  ),
                  ChoiceChip(
                    label: Text(l10n.smartPlaylistAnyOr),
                    visualDensity: VisualDensity.compact,
                    selected: group.match == 'any',
                    onSelected: (_) {
                      setState(() => group.match = 'any');
                      _schedulePreview();
                    },
                  ),
                ],
              ),
            ),
            if (onRemoveGroup != null)
              IconButton(
                tooltip: l10n.brwRemoveGroup,
                visualDensity: VisualDensity.compact,
                onPressed: onRemoveGroup,
                icon: Icon(LucideIcons.trash2, size: 15, color: c.err),
              ),
          ],
        ),
        const SizedBox(height: AppTokens.spaceSm),
        for (var i = 0; i < group.rows.length; i++) ...[
          _buildRuleRow(
            context,
            group,
            i,
            regularPlaylists,
            canRemove: canRemoveRow,
          ),
          const SizedBox(height: AppTokens.spaceSm),
        ],
        for (var gIdx = 0; gIdx < group.groups.length; gIdx++) ...[
          _buildRuleGroupSection(
            context,
            group.groups[gIdx],
            regularPlaylists,
            depth: depth + 1,
            onRemoveGroup: () => _removeNestedGroup(group, gIdx),
          ),
          const SizedBox(height: AppTokens.spaceSm),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            TextButton.icon(
              onPressed: () => _addRow(group),
              icon: const Icon(LucideIcons.plus, size: 15),
              label: Text(l10n.smartPlaylistAddRule),
            ),
            if (depth < _maxUiGroupDepth)
              TextButton.icon(
                onPressed: () => _addNestedGroup(group),
                icon: const Icon(LucideIcons.folderPlus, size: 15),
                label: Text(l10n.smartPlaylistAddGroup),
              ),
          ],
        ),
      ],
    );

    if (isRoot) return body;

    return Container(
      margin: const EdgeInsets.only(left: 10),
      padding: const EdgeInsets.all(AppTokens.spaceSm),
      decoration: BoxDecoration(
        color: c.card.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(AppTokens.radiusMd),
        border: Border.all(color: c.accent.withValues(alpha: 0.35)),
      ),
      child: body,
    );
  }

  Widget _buildRuleRow(
    BuildContext context,
    _EditableRuleGroup group,
    int index,
    List<Playlist> regularPlaylists, {
    required bool canRemove,
  }) {
    final c = context.colors;
    final l10n = context.l10n;
    final row = group.rows[index];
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
                decoration: InputDecoration(
                  labelText: l10n.smartPlaylistValue,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<bool>(
                    value: row.boolValue,
                    isDense: true,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(
                        value: true,
                        child: Text(l10n.smartPlaylistYes),
                      ),
                      DropdownMenuItem(
                        value: false,
                        child: Text(l10n.smartPlaylistNo),
                      ),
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
            if (!matched) {
              row.controller.text = selectedId;
            }
            valueWidget = SizedBox(
              width: valWidth,
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: l10n.brwPlaylistLabel,
                  contentPadding: const EdgeInsets.symmetric(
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
                  labelText: l10n.smartPlaylistValue,
                  hintText: _ruleFieldHint(l10n, spec),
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
                  decoration: InputDecoration(
                    labelText: l10n.smartPlaylistField,
                    contentPadding: const EdgeInsets.symmetric(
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
                              _ruleFieldLabel(l10n, f),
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
                  decoration: InputDecoration(
                    labelText: l10n.smartPlaylistOperator,
                    contentPadding: const EdgeInsets.symmetric(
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
                              _operatorLabel(l10n, e.key, e.value),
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
                tooltip: l10n.brwRemoveRule,
                onPressed: canRemove ? () => _removeRow(group, index) : null,
                icon: Icon(
                  LucideIcons.trash2,
                  size: 16,
                  color: canRemove ? c.dim : c.faint,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
