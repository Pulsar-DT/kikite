import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../core/api/subsonic_client.dart';
import '../../core/theme/tokens.dart';
import 'playlist_dialogs.dart';

enum _RuleFieldKind { text, number, boolean }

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
  _RuleFieldSpec('year', 'Year', _RuleFieldKind.number, 'e.g. 2001'),
  _RuleFieldSpec('starred', 'Starred', _RuleFieldKind.boolean, ''),
  _RuleFieldSpec('playCount', 'Play Count', _RuleFieldKind.number, 'e.g. 5'),
  _RuleFieldSpec('bitrate', 'Bitrate (kbps)', _RuleFieldKind.number, 'e.g. 320'),
  _RuleFieldSpec('neverPlayed', 'Never Played', _RuleFieldKind.boolean, ''),
  _RuleFieldSpec(
    'addedWithinDays',
    'Added Within Days',
    _RuleFieldKind.number,
    'e.g. 30',
  ),
];

const Map<String, String> _kTextOps = {
  'contains': 'contains',
  'notContains': 'does not contain',
  'is': 'is',
  'isNot': 'is not',
};

const Map<String, String> _kNumberOps = {
  'gte': '>=',
  'gt': '>',
  'eq': '=',
  'neq': '!=',
  'lte': '<=',
  'lt': '<',
};

const Map<String, String> _kBoolOps = {
  'is': 'is',
};

const Map<String, String> _kSortOptions = {
  'random': 'Random',
  'playCountDesc': 'Most played',
  'playCountAsc': 'Least played',
  'recentlyAdded': 'Recently added',
  'yearDesc': 'Year (newest)',
  'yearAsc': 'Year (oldest)',
  'titleAsc': 'Title (A-Z)',
  'artistAsc': 'Artist (A-Z)',
};

_RuleFieldSpec _specForField(String field) => _kRuleFields.firstWhere(
  (f) => f.key == field,
  orElse: () => _kRuleFields.first,
);

Map<String, String> _opsForField(String field) => switch (_specForField(field).kind) {
  _RuleFieldKind.text => _kTextOps,
  _RuleFieldKind.number => _kNumberOps,
  _RuleFieldKind.boolean => _kBoolOps,
};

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

class _SmartPlaylistDialog extends StatefulWidget {
  const _SmartPlaylistDialog({this.existing});

  final SmartPlaylist? existing;

  @override
  State<_SmartPlaylistDialog> createState() => _SmartPlaylistDialogState();
}

class _SmartPlaylistDialogState extends State<_SmartPlaylistDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _commentCtrl;
  late final TextEditingController _maxItemsCtrl;
  late String _match;
  late String _sortBy;
  late bool _isPublic;
  late final List<_EditableCondition> _rows;
  String? _validationError;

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
    _sortBy = _kSortOptions.containsKey(ex?.sortBy)
        ? ex!.sortBy
        : 'random';
    _isPublic = ex?.public ?? false;

    if (ex != null && ex.rules.conditions.isNotEmpty) {
      _rows = [
        for (final cond in ex.rules.conditions)
          _EditableCondition(
            field: _specForField(cond.field).key,
            op: _opsForField(cond.field).containsKey(cond.op)
                ? cond.op
                : _opsForField(cond.field).keys.first,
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
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _commentCtrl.dispose();
    _maxItemsCtrl.dispose();
    for (final row in _rows) {
      row.dispose();
    }
    super.dispose();
  }

  void _addRow() {
    setState(() {
      _rows.add(_EditableCondition(field: 'genre', op: 'contains'));
    });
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
  }

  void _submit() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      setState(() => _validationError = 'Please enter a playlist name.');
      return;
    }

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
          setState(
            () => _validationError =
                'Enter a valid number for "${spec.label}".',
          );
          return;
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
          setState(
            () => _validationError = 'Enter a value for "${spec.label}".',
          );
          return;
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
        rules: SmartPlaylistRules(match: _match, conditions: conditions),
        sortBy: _sortBy,
        maxItems: maxItems,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = context.colors;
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
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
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
              Row(
                children: [
                  Text(
                    'Match',
                    style: TextStyle(
                      color: c.text,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 10),
                  ChoiceChip(
                    label: const Text('All rules'),
                    selected: _match == 'all',
                    onSelected: (_) => setState(() => _match = 'all'),
                  ),
                  const SizedBox(width: 6),
                  ChoiceChip(
                    label: const Text('Any rule'),
                    selected: _match == 'any',
                    onSelected: (_) => setState(() => _match = 'any'),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceMd),
              for (var i = 0; i < _rows.length; i++) ...[
                _buildRuleRow(context, i),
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
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: InputDecorator(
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
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _sortBy = val);
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: AppTokens.spaceMd),
                  Expanded(
                    child: TextField(
                      controller: _maxItemsCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Max items'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.spaceSm),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Public playlist'),
                value: _isPublic,
                onChanged: (v) => setState(() => _isPublic = v),
              ),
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

  Widget _buildRuleRow(BuildContext context, int index) {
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
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SizedBox(
            width: 158,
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
                      DropdownMenuItem(value: f.key, child: Text(f.label)),
                  ],
                  onChanged: (val) {
                    if (val == null) return;
                    setState(() {
                      row.field = val;
                      final nextOps = _opsForField(val);
                      if (!nextOps.containsKey(row.op)) {
                        row.op = nextOps.keys.first;
                      }
                      _validationError = null;
                    });
                  },
                ),
              ),
            ),
          ),
          SizedBox(
            width: 132,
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
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (val) {
                    if (val != null) setState(() => row.op = val);
                  },
                ),
              ),
            ),
          ),
          if (spec.kind == _RuleFieldKind.boolean)
            SizedBox(
              width: 112,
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
                      if (val != null) setState(() => row.boolValue = val);
                    },
                  ),
                ),
              ),
            )
          else
            SizedBox(
              width: 170,
              child: TextField(
                controller: row.controller,
                keyboardType: spec.kind == _RuleFieldKind.number
                    ? TextInputType.number
                    : TextInputType.text,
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
            ),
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
      ),
    );
  }
}
