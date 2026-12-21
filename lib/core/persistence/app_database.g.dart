// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $ServersTable extends Servers with TableInfo<$ServersTable, Server> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ServersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _baseUrlMeta = const VerificationMeta(
    'baseUrl',
  );
  @override
  late final GeneratedColumn<String> baseUrl = GeneratedColumn<String>(
    'base_url',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _authModeMeta = const VerificationMeta(
    'authMode',
  );
  @override
  late final GeneratedColumn<String> authMode = GeneratedColumn<String>(
    'auth_mode',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _usernameMeta = const VerificationMeta(
    'username',
  );
  @override
  late final GeneratedColumn<String> username = GeneratedColumn<String>(
    'username',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _credentialMeta = const VerificationMeta(
    'credential',
  );
  @override
  late final GeneratedColumn<String> credential = GeneratedColumn<String>(
    'credential',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _isActiveMeta = const VerificationMeta(
    'isActive',
  );
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
    'is_active',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_active" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _isAdminMeta = const VerificationMeta(
    'isAdmin',
  );
  @override
  late final GeneratedColumn<bool> isAdmin = GeneratedColumn<bool>(
    'is_admin',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_admin" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _serverTypeMeta = const VerificationMeta(
    'serverType',
  );
  @override
  late final GeneratedColumn<String> serverType = GeneratedColumn<String>(
    'server_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _serverVersionMeta = const VerificationMeta(
    'serverVersion',
  );
  @override
  late final GeneratedColumn<String> serverVersion = GeneratedColumn<String>(
    'server_version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _onzokuVersionMeta = const VerificationMeta(
    'onzokuVersion',
  );
  @override
  late final GeneratedColumn<String> onzokuVersion = GeneratedColumn<String>(
    'onzoku_version',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _extensionsJsonMeta = const VerificationMeta(
    'extensionsJson',
  );
  @override
  late final GeneratedColumn<String> extensionsJson = GeneratedColumn<String>(
    'extensions_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    baseUrl,
    authMode,
    username,
    credential,
    isActive,
    isAdmin,
    serverType,
    serverVersion,
    onzokuVersion,
    extensionsJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'servers';
  @override
  VerificationContext validateIntegrity(
    Insertable<Server> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('base_url')) {
      context.handle(
        _baseUrlMeta,
        baseUrl.isAcceptableOrUnknown(data['base_url']!, _baseUrlMeta),
      );
    } else if (isInserting) {
      context.missing(_baseUrlMeta);
    }
    if (data.containsKey('auth_mode')) {
      context.handle(
        _authModeMeta,
        authMode.isAcceptableOrUnknown(data['auth_mode']!, _authModeMeta),
      );
    } else if (isInserting) {
      context.missing(_authModeMeta);
    }
    if (data.containsKey('username')) {
      context.handle(
        _usernameMeta,
        username.isAcceptableOrUnknown(data['username']!, _usernameMeta),
      );
    }
    if (data.containsKey('credential')) {
      context.handle(
        _credentialMeta,
        credential.isAcceptableOrUnknown(data['credential']!, _credentialMeta),
      );
    } else if (isInserting) {
      context.missing(_credentialMeta);
    }
    if (data.containsKey('is_active')) {
      context.handle(
        _isActiveMeta,
        isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta),
      );
    }
    if (data.containsKey('is_admin')) {
      context.handle(
        _isAdminMeta,
        isAdmin.isAcceptableOrUnknown(data['is_admin']!, _isAdminMeta),
      );
    }
    if (data.containsKey('server_type')) {
      context.handle(
        _serverTypeMeta,
        serverType.isAcceptableOrUnknown(data['server_type']!, _serverTypeMeta),
      );
    }
    if (data.containsKey('server_version')) {
      context.handle(
        _serverVersionMeta,
        serverVersion.isAcceptableOrUnknown(
          data['server_version']!,
          _serverVersionMeta,
        ),
      );
    }
    if (data.containsKey('onzoku_version')) {
      context.handle(
        _onzokuVersionMeta,
        onzokuVersion.isAcceptableOrUnknown(
          data['onzoku_version']!,
          _onzokuVersionMeta,
        ),
      );
    }
    if (data.containsKey('extensions_json')) {
      context.handle(
        _extensionsJsonMeta,
        extensionsJson.isAcceptableOrUnknown(
          data['extensions_json']!,
          _extensionsJsonMeta,
        ),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Server map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Server(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      baseUrl: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}base_url'],
      )!,
      authMode: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}auth_mode'],
      )!,
      username: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}username'],
      )!,
      credential: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}credential'],
      )!,
      isActive: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_active'],
      )!,
      isAdmin: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_admin'],
      )!,
      serverType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_type'],
      )!,
      serverVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_version'],
      )!,
      onzokuVersion: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}onzoku_version'],
      )!,
      extensionsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}extensions_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $ServersTable createAlias(String alias) {
    return $ServersTable(attachedDatabase, alias);
  }
}

class Server extends DataClass implements Insertable<Server> {
  final String id;
  final String name;
  final String baseUrl;
  final String authMode;
  final String username;
  final String credential;
  final bool isActive;
  final bool isAdmin;
  final String serverType;
  final String serverVersion;
  final String onzokuVersion;
  final String extensionsJson;
  final DateTime updatedAt;
  const Server({
    required this.id,
    required this.name,
    required this.baseUrl,
    required this.authMode,
    required this.username,
    required this.credential,
    required this.isActive,
    required this.isAdmin,
    required this.serverType,
    required this.serverVersion,
    required this.onzokuVersion,
    required this.extensionsJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['base_url'] = Variable<String>(baseUrl);
    map['auth_mode'] = Variable<String>(authMode);
    map['username'] = Variable<String>(username);
    map['credential'] = Variable<String>(credential);
    map['is_active'] = Variable<bool>(isActive);
    map['is_admin'] = Variable<bool>(isAdmin);
    map['server_type'] = Variable<String>(serverType);
    map['server_version'] = Variable<String>(serverVersion);
    map['onzoku_version'] = Variable<String>(onzokuVersion);
    map['extensions_json'] = Variable<String>(extensionsJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  ServersCompanion toCompanion(bool nullToAbsent) {
    return ServersCompanion(
      id: Value(id),
      name: Value(name),
      baseUrl: Value(baseUrl),
      authMode: Value(authMode),
      username: Value(username),
      credential: Value(credential),
      isActive: Value(isActive),
      isAdmin: Value(isAdmin),
      serverType: Value(serverType),
      serverVersion: Value(serverVersion),
      onzokuVersion: Value(onzokuVersion),
      extensionsJson: Value(extensionsJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory Server.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Server(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      baseUrl: serializer.fromJson<String>(json['baseUrl']),
      authMode: serializer.fromJson<String>(json['authMode']),
      username: serializer.fromJson<String>(json['username']),
      credential: serializer.fromJson<String>(json['credential']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      isAdmin: serializer.fromJson<bool>(json['isAdmin']),
      serverType: serializer.fromJson<String>(json['serverType']),
      serverVersion: serializer.fromJson<String>(json['serverVersion']),
      onzokuVersion: serializer.fromJson<String>(json['onzokuVersion']),
      extensionsJson: serializer.fromJson<String>(json['extensionsJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'baseUrl': serializer.toJson<String>(baseUrl),
      'authMode': serializer.toJson<String>(authMode),
      'username': serializer.toJson<String>(username),
      'credential': serializer.toJson<String>(credential),
      'isActive': serializer.toJson<bool>(isActive),
      'isAdmin': serializer.toJson<bool>(isAdmin),
      'serverType': serializer.toJson<String>(serverType),
      'serverVersion': serializer.toJson<String>(serverVersion),
      'onzokuVersion': serializer.toJson<String>(onzokuVersion),
      'extensionsJson': serializer.toJson<String>(extensionsJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  Server copyWith({
    String? id,
    String? name,
    String? baseUrl,
    String? authMode,
    String? username,
    String? credential,
    bool? isActive,
    bool? isAdmin,
    String? serverType,
    String? serverVersion,
    String? onzokuVersion,
    String? extensionsJson,
    DateTime? updatedAt,
  }) => Server(
    id: id ?? this.id,
    name: name ?? this.name,
    baseUrl: baseUrl ?? this.baseUrl,
    authMode: authMode ?? this.authMode,
    username: username ?? this.username,
    credential: credential ?? this.credential,
    isActive: isActive ?? this.isActive,
    isAdmin: isAdmin ?? this.isAdmin,
    serverType: serverType ?? this.serverType,
    serverVersion: serverVersion ?? this.serverVersion,
    onzokuVersion: onzokuVersion ?? this.onzokuVersion,
    extensionsJson: extensionsJson ?? this.extensionsJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  Server copyWithCompanion(ServersCompanion data) {
    return Server(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      baseUrl: data.baseUrl.present ? data.baseUrl.value : this.baseUrl,
      authMode: data.authMode.present ? data.authMode.value : this.authMode,
      username: data.username.present ? data.username.value : this.username,
      credential: data.credential.present
          ? data.credential.value
          : this.credential,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      isAdmin: data.isAdmin.present ? data.isAdmin.value : this.isAdmin,
      serverType: data.serverType.present
          ? data.serverType.value
          : this.serverType,
      serverVersion: data.serverVersion.present
          ? data.serverVersion.value
          : this.serverVersion,
      onzokuVersion: data.onzokuVersion.present
          ? data.onzokuVersion.value
          : this.onzokuVersion,
      extensionsJson: data.extensionsJson.present
          ? data.extensionsJson.value
          : this.extensionsJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Server(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('baseUrl: $baseUrl, ')
          ..write('authMode: $authMode, ')
          ..write('username: $username, ')
          ..write('credential: $credential, ')
          ..write('isActive: $isActive, ')
          ..write('isAdmin: $isAdmin, ')
          ..write('serverType: $serverType, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('onzokuVersion: $onzokuVersion, ')
          ..write('extensionsJson: $extensionsJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    baseUrl,
    authMode,
    username,
    credential,
    isActive,
    isAdmin,
    serverType,
    serverVersion,
    onzokuVersion,
    extensionsJson,
    updatedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Server &&
          other.id == this.id &&
          other.name == this.name &&
          other.baseUrl == this.baseUrl &&
          other.authMode == this.authMode &&
          other.username == this.username &&
          other.credential == this.credential &&
          other.isActive == this.isActive &&
          other.isAdmin == this.isAdmin &&
          other.serverType == this.serverType &&
          other.serverVersion == this.serverVersion &&
          other.onzokuVersion == this.onzokuVersion &&
          other.extensionsJson == this.extensionsJson &&
          other.updatedAt == this.updatedAt);
}

class ServersCompanion extends UpdateCompanion<Server> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> baseUrl;
  final Value<String> authMode;
  final Value<String> username;
  final Value<String> credential;
  final Value<bool> isActive;
  final Value<bool> isAdmin;
  final Value<String> serverType;
  final Value<String> serverVersion;
  final Value<String> onzokuVersion;
  final Value<String> extensionsJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const ServersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.baseUrl = const Value.absent(),
    this.authMode = const Value.absent(),
    this.username = const Value.absent(),
    this.credential = const Value.absent(),
    this.isActive = const Value.absent(),
    this.isAdmin = const Value.absent(),
    this.serverType = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.onzokuVersion = const Value.absent(),
    this.extensionsJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ServersCompanion.insert({
    required String id,
    required String name,
    required String baseUrl,
    required String authMode,
    this.username = const Value.absent(),
    required String credential,
    this.isActive = const Value.absent(),
    this.isAdmin = const Value.absent(),
    this.serverType = const Value.absent(),
    this.serverVersion = const Value.absent(),
    this.onzokuVersion = const Value.absent(),
    this.extensionsJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       baseUrl = Value(baseUrl),
       authMode = Value(authMode),
       credential = Value(credential);
  static Insertable<Server> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? baseUrl,
    Expression<String>? authMode,
    Expression<String>? username,
    Expression<String>? credential,
    Expression<bool>? isActive,
    Expression<bool>? isAdmin,
    Expression<String>? serverType,
    Expression<String>? serverVersion,
    Expression<String>? onzokuVersion,
    Expression<String>? extensionsJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (baseUrl != null) 'base_url': baseUrl,
      if (authMode != null) 'auth_mode': authMode,
      if (username != null) 'username': username,
      if (credential != null) 'credential': credential,
      if (isActive != null) 'is_active': isActive,
      if (isAdmin != null) 'is_admin': isAdmin,
      if (serverType != null) 'server_type': serverType,
      if (serverVersion != null) 'server_version': serverVersion,
      if (onzokuVersion != null) 'onzoku_version': onzokuVersion,
      if (extensionsJson != null) 'extensions_json': extensionsJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ServersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? baseUrl,
    Value<String>? authMode,
    Value<String>? username,
    Value<String>? credential,
    Value<bool>? isActive,
    Value<bool>? isAdmin,
    Value<String>? serverType,
    Value<String>? serverVersion,
    Value<String>? onzokuVersion,
    Value<String>? extensionsJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return ServersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      baseUrl: baseUrl ?? this.baseUrl,
      authMode: authMode ?? this.authMode,
      username: username ?? this.username,
      credential: credential ?? this.credential,
      isActive: isActive ?? this.isActive,
      isAdmin: isAdmin ?? this.isAdmin,
      serverType: serverType ?? this.serverType,
      serverVersion: serverVersion ?? this.serverVersion,
      onzokuVersion: onzokuVersion ?? this.onzokuVersion,
      extensionsJson: extensionsJson ?? this.extensionsJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (baseUrl.present) {
      map['base_url'] = Variable<String>(baseUrl.value);
    }
    if (authMode.present) {
      map['auth_mode'] = Variable<String>(authMode.value);
    }
    if (username.present) {
      map['username'] = Variable<String>(username.value);
    }
    if (credential.present) {
      map['credential'] = Variable<String>(credential.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (isAdmin.present) {
      map['is_admin'] = Variable<bool>(isAdmin.value);
    }
    if (serverType.present) {
      map['server_type'] = Variable<String>(serverType.value);
    }
    if (serverVersion.present) {
      map['server_version'] = Variable<String>(serverVersion.value);
    }
    if (onzokuVersion.present) {
      map['onzoku_version'] = Variable<String>(onzokuVersion.value);
    }
    if (extensionsJson.present) {
      map['extensions_json'] = Variable<String>(extensionsJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ServersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('baseUrl: $baseUrl, ')
          ..write('authMode: $authMode, ')
          ..write('username: $username, ')
          ..write('credential: $credential, ')
          ..write('isActive: $isActive, ')
          ..write('isAdmin: $isAdmin, ')
          ..write('serverType: $serverType, ')
          ..write('serverVersion: $serverVersion, ')
          ..write('onzokuVersion: $onzokuVersion, ')
          ..write('extensionsJson: $extensionsJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $KvSettingsTable extends KvSettings
    with TableInfo<$KvSettingsTable, KvSetting> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $KvSettingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _keyMeta = const VerificationMeta('key');
  @override
  late final GeneratedColumn<String> key = GeneratedColumn<String>(
    'key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
    'value',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [key, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'kv_settings';
  @override
  VerificationContext validateIntegrity(
    Insertable<KvSetting> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('key')) {
      context.handle(
        _keyMeta,
        key.isAcceptableOrUnknown(data['key']!, _keyMeta),
      );
    } else if (isInserting) {
      context.missing(_keyMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
        _valueMeta,
        value.isAcceptableOrUnknown(data['value']!, _valueMeta),
      );
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {key};
  @override
  KvSetting map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return KvSetting(
      key: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}key'],
      )!,
      value: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}value'],
      )!,
    );
  }

  @override
  $KvSettingsTable createAlias(String alias) {
    return $KvSettingsTable(attachedDatabase, alias);
  }
}

class KvSetting extends DataClass implements Insertable<KvSetting> {
  final String key;
  final String value;
  const KvSetting({required this.key, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['key'] = Variable<String>(key);
    map['value'] = Variable<String>(value);
    return map;
  }

  KvSettingsCompanion toCompanion(bool nullToAbsent) {
    return KvSettingsCompanion(key: Value(key), value: Value(value));
  }

  factory KvSetting.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return KvSetting(
      key: serializer.fromJson<String>(json['key']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'key': serializer.toJson<String>(key),
      'value': serializer.toJson<String>(value),
    };
  }

  KvSetting copyWith({String? key, String? value}) =>
      KvSetting(key: key ?? this.key, value: value ?? this.value);
  KvSetting copyWithCompanion(KvSettingsCompanion data) {
    return KvSetting(
      key: data.key.present ? data.key.value : this.key,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('KvSetting(')
          ..write('key: $key, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(key, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is KvSetting &&
          other.key == this.key &&
          other.value == this.value);
}

class KvSettingsCompanion extends UpdateCompanion<KvSetting> {
  final Value<String> key;
  final Value<String> value;
  final Value<int> rowid;
  const KvSettingsCompanion({
    this.key = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  KvSettingsCompanion.insert({
    required String key,
    required String value,
    this.rowid = const Value.absent(),
  }) : key = Value(key),
       value = Value(value);
  static Insertable<KvSetting> custom({
    Expression<String>? key,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (key != null) 'key': key,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  KvSettingsCompanion copyWith({
    Value<String>? key,
    Value<String>? value,
    Value<int>? rowid,
  }) {
    return KvSettingsCompanion(
      key: key ?? this.key,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (key.present) {
      map['key'] = Variable<String>(key.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('KvSettingsCompanion(')
          ..write('key: $key, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AppLogsTable extends AppLogs with TableInfo<$AppLogsTable, AppLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AppLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<String> level = GeneratedColumn<String>(
    'level',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _messageMeta = const VerificationMeta(
    'message',
  );
  @override
  late final GeneratedColumn<String> message = GeneratedColumn<String>(
    'message',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, createdAt, level, message];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'app_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<AppLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('level')) {
      context.handle(
        _levelMeta,
        level.isAcceptableOrUnknown(data['level']!, _levelMeta),
      );
    } else if (isInserting) {
      context.missing(_levelMeta);
    }
    if (data.containsKey('message')) {
      context.handle(
        _messageMeta,
        message.isAcceptableOrUnknown(data['message']!, _messageMeta),
      );
    } else if (isInserting) {
      context.missing(_messageMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  AppLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AppLog(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      level: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}level'],
      )!,
      message: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}message'],
      )!,
    );
  }

  @override
  $AppLogsTable createAlias(String alias) {
    return $AppLogsTable(attachedDatabase, alias);
  }
}

class AppLog extends DataClass implements Insertable<AppLog> {
  final int id;
  final DateTime createdAt;
  final String level;
  final String message;
  const AppLog({
    required this.id,
    required this.createdAt,
    required this.level,
    required this.message,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['level'] = Variable<String>(level);
    map['message'] = Variable<String>(message);
    return map;
  }

  AppLogsCompanion toCompanion(bool nullToAbsent) {
    return AppLogsCompanion(
      id: Value(id),
      createdAt: Value(createdAt),
      level: Value(level),
      message: Value(message),
    );
  }

  factory AppLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AppLog(
      id: serializer.fromJson<int>(json['id']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      level: serializer.fromJson<String>(json['level']),
      message: serializer.fromJson<String>(json['message']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'level': serializer.toJson<String>(level),
      'message': serializer.toJson<String>(message),
    };
  }

  AppLog copyWith({
    int? id,
    DateTime? createdAt,
    String? level,
    String? message,
  }) => AppLog(
    id: id ?? this.id,
    createdAt: createdAt ?? this.createdAt,
    level: level ?? this.level,
    message: message ?? this.message,
  );
  AppLog copyWithCompanion(AppLogsCompanion data) {
    return AppLog(
      id: data.id.present ? data.id.value : this.id,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      level: data.level.present ? data.level.value : this.level,
      message: data.message.present ? data.message.value : this.message,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AppLog(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('level: $level, ')
          ..write('message: $message')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, createdAt, level, message);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AppLog &&
          other.id == this.id &&
          other.createdAt == this.createdAt &&
          other.level == this.level &&
          other.message == this.message);
}

class AppLogsCompanion extends UpdateCompanion<AppLog> {
  final Value<int> id;
  final Value<DateTime> createdAt;
  final Value<String> level;
  final Value<String> message;
  const AppLogsCompanion({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.level = const Value.absent(),
    this.message = const Value.absent(),
  });
  AppLogsCompanion.insert({
    this.id = const Value.absent(),
    this.createdAt = const Value.absent(),
    required String level,
    required String message,
  }) : level = Value(level),
       message = Value(message);
  static Insertable<AppLog> custom({
    Expression<int>? id,
    Expression<DateTime>? createdAt,
    Expression<String>? level,
    Expression<String>? message,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (createdAt != null) 'created_at': createdAt,
      if (level != null) 'level': level,
      if (message != null) 'message': message,
    });
  }

  AppLogsCompanion copyWith({
    Value<int>? id,
    Value<DateTime>? createdAt,
    Value<String>? level,
    Value<String>? message,
  }) {
    return AppLogsCompanion(
      id: id ?? this.id,
      createdAt: createdAt ?? this.createdAt,
      level: level ?? this.level,
      message: message ?? this.message,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (level.present) {
      map['level'] = Variable<String>(level.value);
    }
    if (message.present) {
      map['message'] = Variable<String>(message.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AppLogsCompanion(')
          ..write('id: $id, ')
          ..write('createdAt: $createdAt, ')
          ..write('level: $level, ')
          ..write('message: $message')
          ..write(')'))
        .toString();
  }
}

class $DownloadedTracksTable extends DownloadedTracks
    with TableInfo<$DownloadedTracksTable, DownloadedTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadedTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _albumMeta = const VerificationMeta('album');
  @override
  late final GeneratedColumn<String> album = GeneratedColumn<String>(
    'album',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _coverIdMeta = const VerificationMeta(
    'coverId',
  );
  @override
  late final GeneratedColumn<String> coverId = GeneratedColumn<String>(
    'cover_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _trackJsonMeta = const VerificationMeta(
    'trackJson',
  );
  @override
  late final GeneratedColumn<String> trackJson = GeneratedColumn<String>(
    'track_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _localPathMeta = const VerificationMeta(
    'localPath',
  );
  @override
  late final GeneratedColumn<String> localPath = GeneratedColumn<String>(
    'local_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _coverPathMeta = const VerificationMeta(
    'coverPath',
  );
  @override
  late final GeneratedColumn<String> coverPath = GeneratedColumn<String>(
    'cover_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lyricsJsonMeta = const VerificationMeta(
    'lyricsJson',
  );
  @override
  late final GeneratedColumn<String> lyricsJson = GeneratedColumn<String>(
    'lyrics_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _qualityPresetMeta = const VerificationMeta(
    'qualityPreset',
  );
  @override
  late final GeneratedColumn<String> qualityPreset = GeneratedColumn<String>(
    'quality_preset',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('max'),
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('raw'),
  );
  static const VerificationMeta _bitRateMeta = const VerificationMeta(
    'bitRate',
  );
  @override
  late final GeneratedColumn<int> bitRate = GeneratedColumn<int>(
    'bit_rate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _fileBytesMeta = const VerificationMeta(
    'fileBytes',
  );
  @override
  late final GeneratedColumn<int> fileBytes = GeneratedColumn<int>(
    'file_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('queued'),
  );
  static const VerificationMeta _bytesReceivedMeta = const VerificationMeta(
    'bytesReceived',
  );
  @override
  late final GeneratedColumn<int> bytesReceived = GeneratedColumn<int>(
    'bytes_received',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _totalBytesMeta = const VerificationMeta(
    'totalBytes',
  );
  @override
  late final GeneratedColumn<int> totalBytes = GeneratedColumn<int>(
    'total_bytes',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _errorMessageMeta = const VerificationMeta(
    'errorMessage',
  );
  @override
  late final GeneratedColumn<String> errorMessage = GeneratedColumn<String>(
    'error_message',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastPlayedAt = GeneratedColumn<DateTime>(
    'last_played_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _completedAtMeta = const VerificationMeta(
    'completedAt',
  );
  @override
  late final GeneratedColumn<DateTime> completedAt = GeneratedColumn<DateTime>(
    'completed_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    trackId,
    title,
    artist,
    album,
    coverId,
    trackJson,
    localPath,
    coverPath,
    lyricsJson,
    qualityPreset,
    format,
    bitRate,
    fileBytes,
    status,
    bytesReceived,
    totalBytes,
    errorMessage,
    addedAt,
    lastPlayedAt,
    completedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloaded_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<DownloadedTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    }
    if (data.containsKey('album')) {
      context.handle(
        _albumMeta,
        album.isAcceptableOrUnknown(data['album']!, _albumMeta),
      );
    }
    if (data.containsKey('cover_id')) {
      context.handle(
        _coverIdMeta,
        coverId.isAcceptableOrUnknown(data['cover_id']!, _coverIdMeta),
      );
    }
    if (data.containsKey('track_json')) {
      context.handle(
        _trackJsonMeta,
        trackJson.isAcceptableOrUnknown(data['track_json']!, _trackJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_trackJsonMeta);
    }
    if (data.containsKey('local_path')) {
      context.handle(
        _localPathMeta,
        localPath.isAcceptableOrUnknown(data['local_path']!, _localPathMeta),
      );
    }
    if (data.containsKey('cover_path')) {
      context.handle(
        _coverPathMeta,
        coverPath.isAcceptableOrUnknown(data['cover_path']!, _coverPathMeta),
      );
    }
    if (data.containsKey('lyrics_json')) {
      context.handle(
        _lyricsJsonMeta,
        lyricsJson.isAcceptableOrUnknown(data['lyrics_json']!, _lyricsJsonMeta),
      );
    }
    if (data.containsKey('quality_preset')) {
      context.handle(
        _qualityPresetMeta,
        qualityPreset.isAcceptableOrUnknown(
          data['quality_preset']!,
          _qualityPresetMeta,
        ),
      );
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    }
    if (data.containsKey('bit_rate')) {
      context.handle(
        _bitRateMeta,
        bitRate.isAcceptableOrUnknown(data['bit_rate']!, _bitRateMeta),
      );
    }
    if (data.containsKey('file_bytes')) {
      context.handle(
        _fileBytesMeta,
        fileBytes.isAcceptableOrUnknown(data['file_bytes']!, _fileBytesMeta),
      );
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    }
    if (data.containsKey('bytes_received')) {
      context.handle(
        _bytesReceivedMeta,
        bytesReceived.isAcceptableOrUnknown(
          data['bytes_received']!,
          _bytesReceivedMeta,
        ),
      );
    }
    if (data.containsKey('total_bytes')) {
      context.handle(
        _totalBytesMeta,
        totalBytes.isAcceptableOrUnknown(data['total_bytes']!, _totalBytesMeta),
      );
    }
    if (data.containsKey('error_message')) {
      context.handle(
        _errorMessageMeta,
        errorMessage.isAcceptableOrUnknown(
          data['error_message']!,
          _errorMessageMeta,
        ),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    }
    if (data.containsKey('completed_at')) {
      context.handle(
        _completedAtMeta,
        completedAt.isAcceptableOrUnknown(
          data['completed_at']!,
          _completedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, trackId};
  @override
  DownloadedTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadedTrack(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      album: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album'],
      )!,
      coverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_id'],
      )!,
      trackJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_json'],
      )!,
      localPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}local_path'],
      )!,
      coverPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_path'],
      ),
      lyricsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}lyrics_json'],
      ),
      qualityPreset: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quality_preset'],
      )!,
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
      bitRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bit_rate'],
      )!,
      fileBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_bytes'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      bytesReceived: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bytes_received'],
      )!,
      totalBytes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}total_bytes'],
      )!,
      errorMessage: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}error_message'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_played_at'],
      )!,
      completedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}completed_at'],
      ),
    );
  }

  @override
  $DownloadedTracksTable createAlias(String alias) {
    return $DownloadedTracksTable(attachedDatabase, alias);
  }
}

class DownloadedTrack extends DataClass implements Insertable<DownloadedTrack> {
  final String serverId;
  final String trackId;
  final String title;
  final String artist;
  final String album;
  final String coverId;
  final String trackJson;
  final String localPath;
  final String? coverPath;
  final String? lyricsJson;
  final String qualityPreset;
  final String format;
  final int bitRate;
  final int fileBytes;
  final String status;
  final int bytesReceived;
  final int totalBytes;
  final String? errorMessage;
  final DateTime addedAt;
  final DateTime lastPlayedAt;
  final DateTime? completedAt;
  const DownloadedTrack({
    required this.serverId,
    required this.trackId,
    required this.title,
    required this.artist,
    required this.album,
    required this.coverId,
    required this.trackJson,
    required this.localPath,
    this.coverPath,
    this.lyricsJson,
    required this.qualityPreset,
    required this.format,
    required this.bitRate,
    required this.fileBytes,
    required this.status,
    required this.bytesReceived,
    required this.totalBytes,
    this.errorMessage,
    required this.addedAt,
    required this.lastPlayedAt,
    this.completedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['track_id'] = Variable<String>(trackId);
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    map['album'] = Variable<String>(album);
    map['cover_id'] = Variable<String>(coverId);
    map['track_json'] = Variable<String>(trackJson);
    map['local_path'] = Variable<String>(localPath);
    if (!nullToAbsent || coverPath != null) {
      map['cover_path'] = Variable<String>(coverPath);
    }
    if (!nullToAbsent || lyricsJson != null) {
      map['lyrics_json'] = Variable<String>(lyricsJson);
    }
    map['quality_preset'] = Variable<String>(qualityPreset);
    map['format'] = Variable<String>(format);
    map['bit_rate'] = Variable<int>(bitRate);
    map['file_bytes'] = Variable<int>(fileBytes);
    map['status'] = Variable<String>(status);
    map['bytes_received'] = Variable<int>(bytesReceived);
    map['total_bytes'] = Variable<int>(totalBytes);
    if (!nullToAbsent || errorMessage != null) {
      map['error_message'] = Variable<String>(errorMessage);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    map['last_played_at'] = Variable<DateTime>(lastPlayedAt);
    if (!nullToAbsent || completedAt != null) {
      map['completed_at'] = Variable<DateTime>(completedAt);
    }
    return map;
  }

  DownloadedTracksCompanion toCompanion(bool nullToAbsent) {
    return DownloadedTracksCompanion(
      serverId: Value(serverId),
      trackId: Value(trackId),
      title: Value(title),
      artist: Value(artist),
      album: Value(album),
      coverId: Value(coverId),
      trackJson: Value(trackJson),
      localPath: Value(localPath),
      coverPath: coverPath == null && nullToAbsent
          ? const Value.absent()
          : Value(coverPath),
      lyricsJson: lyricsJson == null && nullToAbsent
          ? const Value.absent()
          : Value(lyricsJson),
      qualityPreset: Value(qualityPreset),
      format: Value(format),
      bitRate: Value(bitRate),
      fileBytes: Value(fileBytes),
      status: Value(status),
      bytesReceived: Value(bytesReceived),
      totalBytes: Value(totalBytes),
      errorMessage: errorMessage == null && nullToAbsent
          ? const Value.absent()
          : Value(errorMessage),
      addedAt: Value(addedAt),
      lastPlayedAt: Value(lastPlayedAt),
      completedAt: completedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(completedAt),
    );
  }

  factory DownloadedTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadedTrack(
      serverId: serializer.fromJson<String>(json['serverId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      album: serializer.fromJson<String>(json['album']),
      coverId: serializer.fromJson<String>(json['coverId']),
      trackJson: serializer.fromJson<String>(json['trackJson']),
      localPath: serializer.fromJson<String>(json['localPath']),
      coverPath: serializer.fromJson<String?>(json['coverPath']),
      lyricsJson: serializer.fromJson<String?>(json['lyricsJson']),
      qualityPreset: serializer.fromJson<String>(json['qualityPreset']),
      format: serializer.fromJson<String>(json['format']),
      bitRate: serializer.fromJson<int>(json['bitRate']),
      fileBytes: serializer.fromJson<int>(json['fileBytes']),
      status: serializer.fromJson<String>(json['status']),
      bytesReceived: serializer.fromJson<int>(json['bytesReceived']),
      totalBytes: serializer.fromJson<int>(json['totalBytes']),
      errorMessage: serializer.fromJson<String?>(json['errorMessage']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      lastPlayedAt: serializer.fromJson<DateTime>(json['lastPlayedAt']),
      completedAt: serializer.fromJson<DateTime?>(json['completedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'trackId': serializer.toJson<String>(trackId),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'album': serializer.toJson<String>(album),
      'coverId': serializer.toJson<String>(coverId),
      'trackJson': serializer.toJson<String>(trackJson),
      'localPath': serializer.toJson<String>(localPath),
      'coverPath': serializer.toJson<String?>(coverPath),
      'lyricsJson': serializer.toJson<String?>(lyricsJson),
      'qualityPreset': serializer.toJson<String>(qualityPreset),
      'format': serializer.toJson<String>(format),
      'bitRate': serializer.toJson<int>(bitRate),
      'fileBytes': serializer.toJson<int>(fileBytes),
      'status': serializer.toJson<String>(status),
      'bytesReceived': serializer.toJson<int>(bytesReceived),
      'totalBytes': serializer.toJson<int>(totalBytes),
      'errorMessage': serializer.toJson<String?>(errorMessage),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'lastPlayedAt': serializer.toJson<DateTime>(lastPlayedAt),
      'completedAt': serializer.toJson<DateTime?>(completedAt),
    };
  }

  DownloadedTrack copyWith({
    String? serverId,
    String? trackId,
    String? title,
    String? artist,
    String? album,
    String? coverId,
    String? trackJson,
    String? localPath,
    Value<String?> coverPath = const Value.absent(),
    Value<String?> lyricsJson = const Value.absent(),
    String? qualityPreset,
    String? format,
    int? bitRate,
    int? fileBytes,
    String? status,
    int? bytesReceived,
    int? totalBytes,
    Value<String?> errorMessage = const Value.absent(),
    DateTime? addedAt,
    DateTime? lastPlayedAt,
    Value<DateTime?> completedAt = const Value.absent(),
  }) => DownloadedTrack(
    serverId: serverId ?? this.serverId,
    trackId: trackId ?? this.trackId,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    album: album ?? this.album,
    coverId: coverId ?? this.coverId,
    trackJson: trackJson ?? this.trackJson,
    localPath: localPath ?? this.localPath,
    coverPath: coverPath.present ? coverPath.value : this.coverPath,
    lyricsJson: lyricsJson.present ? lyricsJson.value : this.lyricsJson,
    qualityPreset: qualityPreset ?? this.qualityPreset,
    format: format ?? this.format,
    bitRate: bitRate ?? this.bitRate,
    fileBytes: fileBytes ?? this.fileBytes,
    status: status ?? this.status,
    bytesReceived: bytesReceived ?? this.bytesReceived,
    totalBytes: totalBytes ?? this.totalBytes,
    errorMessage: errorMessage.present ? errorMessage.value : this.errorMessage,
    addedAt: addedAt ?? this.addedAt,
    lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
    completedAt: completedAt.present ? completedAt.value : this.completedAt,
  );
  DownloadedTrack copyWithCompanion(DownloadedTracksCompanion data) {
    return DownloadedTrack(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      album: data.album.present ? data.album.value : this.album,
      coverId: data.coverId.present ? data.coverId.value : this.coverId,
      trackJson: data.trackJson.present ? data.trackJson.value : this.trackJson,
      localPath: data.localPath.present ? data.localPath.value : this.localPath,
      coverPath: data.coverPath.present ? data.coverPath.value : this.coverPath,
      lyricsJson: data.lyricsJson.present
          ? data.lyricsJson.value
          : this.lyricsJson,
      qualityPreset: data.qualityPreset.present
          ? data.qualityPreset.value
          : this.qualityPreset,
      format: data.format.present ? data.format.value : this.format,
      bitRate: data.bitRate.present ? data.bitRate.value : this.bitRate,
      fileBytes: data.fileBytes.present ? data.fileBytes.value : this.fileBytes,
      status: data.status.present ? data.status.value : this.status,
      bytesReceived: data.bytesReceived.present
          ? data.bytesReceived.value
          : this.bytesReceived,
      totalBytes: data.totalBytes.present
          ? data.totalBytes.value
          : this.totalBytes,
      errorMessage: data.errorMessage.present
          ? data.errorMessage.value
          : this.errorMessage,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      completedAt: data.completedAt.present
          ? data.completedAt.value
          : this.completedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadedTrack(')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('coverId: $coverId, ')
          ..write('trackJson: $trackJson, ')
          ..write('localPath: $localPath, ')
          ..write('coverPath: $coverPath, ')
          ..write('lyricsJson: $lyricsJson, ')
          ..write('qualityPreset: $qualityPreset, ')
          ..write('format: $format, ')
          ..write('bitRate: $bitRate, ')
          ..write('fileBytes: $fileBytes, ')
          ..write('status: $status, ')
          ..write('bytesReceived: $bytesReceived, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('addedAt: $addedAt, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('completedAt: $completedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    serverId,
    trackId,
    title,
    artist,
    album,
    coverId,
    trackJson,
    localPath,
    coverPath,
    lyricsJson,
    qualityPreset,
    format,
    bitRate,
    fileBytes,
    status,
    bytesReceived,
    totalBytes,
    errorMessage,
    addedAt,
    lastPlayedAt,
    completedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadedTrack &&
          other.serverId == this.serverId &&
          other.trackId == this.trackId &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.album == this.album &&
          other.coverId == this.coverId &&
          other.trackJson == this.trackJson &&
          other.localPath == this.localPath &&
          other.coverPath == this.coverPath &&
          other.lyricsJson == this.lyricsJson &&
          other.qualityPreset == this.qualityPreset &&
          other.format == this.format &&
          other.bitRate == this.bitRate &&
          other.fileBytes == this.fileBytes &&
          other.status == this.status &&
          other.bytesReceived == this.bytesReceived &&
          other.totalBytes == this.totalBytes &&
          other.errorMessage == this.errorMessage &&
          other.addedAt == this.addedAt &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.completedAt == this.completedAt);
}

class DownloadedTracksCompanion extends UpdateCompanion<DownloadedTrack> {
  final Value<String> serverId;
  final Value<String> trackId;
  final Value<String> title;
  final Value<String> artist;
  final Value<String> album;
  final Value<String> coverId;
  final Value<String> trackJson;
  final Value<String> localPath;
  final Value<String?> coverPath;
  final Value<String?> lyricsJson;
  final Value<String> qualityPreset;
  final Value<String> format;
  final Value<int> bitRate;
  final Value<int> fileBytes;
  final Value<String> status;
  final Value<int> bytesReceived;
  final Value<int> totalBytes;
  final Value<String?> errorMessage;
  final Value<DateTime> addedAt;
  final Value<DateTime> lastPlayedAt;
  final Value<DateTime?> completedAt;
  final Value<int> rowid;
  const DownloadedTracksCompanion({
    this.serverId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.album = const Value.absent(),
    this.coverId = const Value.absent(),
    this.trackJson = const Value.absent(),
    this.localPath = const Value.absent(),
    this.coverPath = const Value.absent(),
    this.lyricsJson = const Value.absent(),
    this.qualityPreset = const Value.absent(),
    this.format = const Value.absent(),
    this.bitRate = const Value.absent(),
    this.fileBytes = const Value.absent(),
    this.status = const Value.absent(),
    this.bytesReceived = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadedTracksCompanion.insert({
    required String serverId,
    required String trackId,
    required String title,
    this.artist = const Value.absent(),
    this.album = const Value.absent(),
    this.coverId = const Value.absent(),
    required String trackJson,
    this.localPath = const Value.absent(),
    this.coverPath = const Value.absent(),
    this.lyricsJson = const Value.absent(),
    this.qualityPreset = const Value.absent(),
    this.format = const Value.absent(),
    this.bitRate = const Value.absent(),
    this.fileBytes = const Value.absent(),
    this.status = const Value.absent(),
    this.bytesReceived = const Value.absent(),
    this.totalBytes = const Value.absent(),
    this.errorMessage = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.completedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       trackId = Value(trackId),
       title = Value(title),
       trackJson = Value(trackJson);
  static Insertable<DownloadedTrack> custom({
    Expression<String>? serverId,
    Expression<String>? trackId,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? album,
    Expression<String>? coverId,
    Expression<String>? trackJson,
    Expression<String>? localPath,
    Expression<String>? coverPath,
    Expression<String>? lyricsJson,
    Expression<String>? qualityPreset,
    Expression<String>? format,
    Expression<int>? bitRate,
    Expression<int>? fileBytes,
    Expression<String>? status,
    Expression<int>? bytesReceived,
    Expression<int>? totalBytes,
    Expression<String>? errorMessage,
    Expression<DateTime>? addedAt,
    Expression<DateTime>? lastPlayedAt,
    Expression<DateTime>? completedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (trackId != null) 'track_id': trackId,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (album != null) 'album': album,
      if (coverId != null) 'cover_id': coverId,
      if (trackJson != null) 'track_json': trackJson,
      if (localPath != null) 'local_path': localPath,
      if (coverPath != null) 'cover_path': coverPath,
      if (lyricsJson != null) 'lyrics_json': lyricsJson,
      if (qualityPreset != null) 'quality_preset': qualityPreset,
      if (format != null) 'format': format,
      if (bitRate != null) 'bit_rate': bitRate,
      if (fileBytes != null) 'file_bytes': fileBytes,
      if (status != null) 'status': status,
      if (bytesReceived != null) 'bytes_received': bytesReceived,
      if (totalBytes != null) 'total_bytes': totalBytes,
      if (errorMessage != null) 'error_message': errorMessage,
      if (addedAt != null) 'added_at': addedAt,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (completedAt != null) 'completed_at': completedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadedTracksCompanion copyWith({
    Value<String>? serverId,
    Value<String>? trackId,
    Value<String>? title,
    Value<String>? artist,
    Value<String>? album,
    Value<String>? coverId,
    Value<String>? trackJson,
    Value<String>? localPath,
    Value<String?>? coverPath,
    Value<String?>? lyricsJson,
    Value<String>? qualityPreset,
    Value<String>? format,
    Value<int>? bitRate,
    Value<int>? fileBytes,
    Value<String>? status,
    Value<int>? bytesReceived,
    Value<int>? totalBytes,
    Value<String?>? errorMessage,
    Value<DateTime>? addedAt,
    Value<DateTime>? lastPlayedAt,
    Value<DateTime?>? completedAt,
    Value<int>? rowid,
  }) {
    return DownloadedTracksCompanion(
      serverId: serverId ?? this.serverId,
      trackId: trackId ?? this.trackId,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      album: album ?? this.album,
      coverId: coverId ?? this.coverId,
      trackJson: trackJson ?? this.trackJson,
      localPath: localPath ?? this.localPath,
      coverPath: coverPath ?? this.coverPath,
      lyricsJson: lyricsJson ?? this.lyricsJson,
      qualityPreset: qualityPreset ?? this.qualityPreset,
      format: format ?? this.format,
      bitRate: bitRate ?? this.bitRate,
      fileBytes: fileBytes ?? this.fileBytes,
      status: status ?? this.status,
      bytesReceived: bytesReceived ?? this.bytesReceived,
      totalBytes: totalBytes ?? this.totalBytes,
      errorMessage: errorMessage ?? this.errorMessage,
      addedAt: addedAt ?? this.addedAt,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      completedAt: completedAt ?? this.completedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (album.present) {
      map['album'] = Variable<String>(album.value);
    }
    if (coverId.present) {
      map['cover_id'] = Variable<String>(coverId.value);
    }
    if (trackJson.present) {
      map['track_json'] = Variable<String>(trackJson.value);
    }
    if (localPath.present) {
      map['local_path'] = Variable<String>(localPath.value);
    }
    if (coverPath.present) {
      map['cover_path'] = Variable<String>(coverPath.value);
    }
    if (lyricsJson.present) {
      map['lyrics_json'] = Variable<String>(lyricsJson.value);
    }
    if (qualityPreset.present) {
      map['quality_preset'] = Variable<String>(qualityPreset.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (bitRate.present) {
      map['bit_rate'] = Variable<int>(bitRate.value);
    }
    if (fileBytes.present) {
      map['file_bytes'] = Variable<int>(fileBytes.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (bytesReceived.present) {
      map['bytes_received'] = Variable<int>(bytesReceived.value);
    }
    if (totalBytes.present) {
      map['total_bytes'] = Variable<int>(totalBytes.value);
    }
    if (errorMessage.present) {
      map['error_message'] = Variable<String>(errorMessage.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt.value);
    }
    if (completedAt.present) {
      map['completed_at'] = Variable<DateTime>(completedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadedTracksCompanion(')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('album: $album, ')
          ..write('coverId: $coverId, ')
          ..write('trackJson: $trackJson, ')
          ..write('localPath: $localPath, ')
          ..write('coverPath: $coverPath, ')
          ..write('lyricsJson: $lyricsJson, ')
          ..write('qualityPreset: $qualityPreset, ')
          ..write('format: $format, ')
          ..write('bitRate: $bitRate, ')
          ..write('fileBytes: $fileBytes, ')
          ..write('status: $status, ')
          ..write('bytesReceived: $bytesReceived, ')
          ..write('totalBytes: $totalBytes, ')
          ..write('errorMessage: $errorMessage, ')
          ..write('addedAt: $addedAt, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('completedAt: $completedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $DownloadContainersTable extends DownloadContainers
    with TableInfo<$DownloadContainersTable, DownloadContainer> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadContainersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _containerTypeMeta = const VerificationMeta(
    'containerType',
  );
  @override
  late final GeneratedColumn<String> containerType = GeneratedColumn<String>(
    'container_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _containerIdMeta = const VerificationMeta(
    'containerId',
  );
  @override
  late final GeneratedColumn<String> containerId = GeneratedColumn<String>(
    'container_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _subtitleMeta = const VerificationMeta(
    'subtitle',
  );
  @override
  late final GeneratedColumn<String> subtitle = GeneratedColumn<String>(
    'subtitle',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _coverIdMeta = const VerificationMeta(
    'coverId',
  );
  @override
  late final GeneratedColumn<String> coverId = GeneratedColumn<String>(
    'cover_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _trackIdsJsonMeta = const VerificationMeta(
    'trackIdsJson',
  );
  @override
  late final GeneratedColumn<String> trackIdsJson = GeneratedColumn<String>(
    'track_ids_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant('[]'),
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    containerType,
    containerId,
    title,
    subtitle,
    coverId,
    trackIdsJson,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'download_containers';
  @override
  VerificationContext validateIntegrity(
    Insertable<DownloadContainer> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('container_type')) {
      context.handle(
        _containerTypeMeta,
        containerType.isAcceptableOrUnknown(
          data['container_type']!,
          _containerTypeMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_containerTypeMeta);
    }
    if (data.containsKey('container_id')) {
      context.handle(
        _containerIdMeta,
        containerId.isAcceptableOrUnknown(
          data['container_id']!,
          _containerIdMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_containerIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('subtitle')) {
      context.handle(
        _subtitleMeta,
        subtitle.isAcceptableOrUnknown(data['subtitle']!, _subtitleMeta),
      );
    }
    if (data.containsKey('cover_id')) {
      context.handle(
        _coverIdMeta,
        coverId.isAcceptableOrUnknown(data['cover_id']!, _coverIdMeta),
      );
    }
    if (data.containsKey('track_ids_json')) {
      context.handle(
        _trackIdsJsonMeta,
        trackIdsJson.isAcceptableOrUnknown(
          data['track_ids_json']!,
          _trackIdsJsonMeta,
        ),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {
    serverId,
    containerType,
    containerId,
  };
  @override
  DownloadContainer map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadContainer(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      containerType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}container_type'],
      )!,
      containerId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}container_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      subtitle: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}subtitle'],
      )!,
      coverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_id'],
      )!,
      trackIdsJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_ids_json'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $DownloadContainersTable createAlias(String alias) {
    return $DownloadContainersTable(attachedDatabase, alias);
  }
}

class DownloadContainer extends DataClass
    implements Insertable<DownloadContainer> {
  final String serverId;
  final String containerType;
  final String containerId;
  final String title;
  final String subtitle;
  final String coverId;
  final String trackIdsJson;
  final DateTime addedAt;
  const DownloadContainer({
    required this.serverId,
    required this.containerType,
    required this.containerId,
    required this.title,
    required this.subtitle,
    required this.coverId,
    required this.trackIdsJson,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['container_type'] = Variable<String>(containerType);
    map['container_id'] = Variable<String>(containerId);
    map['title'] = Variable<String>(title);
    map['subtitle'] = Variable<String>(subtitle);
    map['cover_id'] = Variable<String>(coverId);
    map['track_ids_json'] = Variable<String>(trackIdsJson);
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  DownloadContainersCompanion toCompanion(bool nullToAbsent) {
    return DownloadContainersCompanion(
      serverId: Value(serverId),
      containerType: Value(containerType),
      containerId: Value(containerId),
      title: Value(title),
      subtitle: Value(subtitle),
      coverId: Value(coverId),
      trackIdsJson: Value(trackIdsJson),
      addedAt: Value(addedAt),
    );
  }

  factory DownloadContainer.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadContainer(
      serverId: serializer.fromJson<String>(json['serverId']),
      containerType: serializer.fromJson<String>(json['containerType']),
      containerId: serializer.fromJson<String>(json['containerId']),
      title: serializer.fromJson<String>(json['title']),
      subtitle: serializer.fromJson<String>(json['subtitle']),
      coverId: serializer.fromJson<String>(json['coverId']),
      trackIdsJson: serializer.fromJson<String>(json['trackIdsJson']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'containerType': serializer.toJson<String>(containerType),
      'containerId': serializer.toJson<String>(containerId),
      'title': serializer.toJson<String>(title),
      'subtitle': serializer.toJson<String>(subtitle),
      'coverId': serializer.toJson<String>(coverId),
      'trackIdsJson': serializer.toJson<String>(trackIdsJson),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  DownloadContainer copyWith({
    String? serverId,
    String? containerType,
    String? containerId,
    String? title,
    String? subtitle,
    String? coverId,
    String? trackIdsJson,
    DateTime? addedAt,
  }) => DownloadContainer(
    serverId: serverId ?? this.serverId,
    containerType: containerType ?? this.containerType,
    containerId: containerId ?? this.containerId,
    title: title ?? this.title,
    subtitle: subtitle ?? this.subtitle,
    coverId: coverId ?? this.coverId,
    trackIdsJson: trackIdsJson ?? this.trackIdsJson,
    addedAt: addedAt ?? this.addedAt,
  );
  DownloadContainer copyWithCompanion(DownloadContainersCompanion data) {
    return DownloadContainer(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      containerType: data.containerType.present
          ? data.containerType.value
          : this.containerType,
      containerId: data.containerId.present
          ? data.containerId.value
          : this.containerId,
      title: data.title.present ? data.title.value : this.title,
      subtitle: data.subtitle.present ? data.subtitle.value : this.subtitle,
      coverId: data.coverId.present ? data.coverId.value : this.coverId,
      trackIdsJson: data.trackIdsJson.present
          ? data.trackIdsJson.value
          : this.trackIdsJson,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadContainer(')
          ..write('serverId: $serverId, ')
          ..write('containerType: $containerType, ')
          ..write('containerId: $containerId, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('coverId: $coverId, ')
          ..write('trackIdsJson: $trackIdsJson, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    serverId,
    containerType,
    containerId,
    title,
    subtitle,
    coverId,
    trackIdsJson,
    addedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadContainer &&
          other.serverId == this.serverId &&
          other.containerType == this.containerType &&
          other.containerId == this.containerId &&
          other.title == this.title &&
          other.subtitle == this.subtitle &&
          other.coverId == this.coverId &&
          other.trackIdsJson == this.trackIdsJson &&
          other.addedAt == this.addedAt);
}

class DownloadContainersCompanion extends UpdateCompanion<DownloadContainer> {
  final Value<String> serverId;
  final Value<String> containerType;
  final Value<String> containerId;
  final Value<String> title;
  final Value<String> subtitle;
  final Value<String> coverId;
  final Value<String> trackIdsJson;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const DownloadContainersCompanion({
    this.serverId = const Value.absent(),
    this.containerType = const Value.absent(),
    this.containerId = const Value.absent(),
    this.title = const Value.absent(),
    this.subtitle = const Value.absent(),
    this.coverId = const Value.absent(),
    this.trackIdsJson = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadContainersCompanion.insert({
    required String serverId,
    required String containerType,
    required String containerId,
    required String title,
    this.subtitle = const Value.absent(),
    this.coverId = const Value.absent(),
    this.trackIdsJson = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       containerType = Value(containerType),
       containerId = Value(containerId),
       title = Value(title);
  static Insertable<DownloadContainer> custom({
    Expression<String>? serverId,
    Expression<String>? containerType,
    Expression<String>? containerId,
    Expression<String>? title,
    Expression<String>? subtitle,
    Expression<String>? coverId,
    Expression<String>? trackIdsJson,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (containerType != null) 'container_type': containerType,
      if (containerId != null) 'container_id': containerId,
      if (title != null) 'title': title,
      if (subtitle != null) 'subtitle': subtitle,
      if (coverId != null) 'cover_id': coverId,
      if (trackIdsJson != null) 'track_ids_json': trackIdsJson,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadContainersCompanion copyWith({
    Value<String>? serverId,
    Value<String>? containerType,
    Value<String>? containerId,
    Value<String>? title,
    Value<String>? subtitle,
    Value<String>? coverId,
    Value<String>? trackIdsJson,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return DownloadContainersCompanion(
      serverId: serverId ?? this.serverId,
      containerType: containerType ?? this.containerType,
      containerId: containerId ?? this.containerId,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      coverId: coverId ?? this.coverId,
      trackIdsJson: trackIdsJson ?? this.trackIdsJson,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (containerType.present) {
      map['container_type'] = Variable<String>(containerType.value);
    }
    if (containerId.present) {
      map['container_id'] = Variable<String>(containerId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (subtitle.present) {
      map['subtitle'] = Variable<String>(subtitle.value);
    }
    if (coverId.present) {
      map['cover_id'] = Variable<String>(coverId.value);
    }
    if (trackIdsJson.present) {
      map['track_ids_json'] = Variable<String>(trackIdsJson.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadContainersCompanion(')
          ..write('serverId: $serverId, ')
          ..write('containerType: $containerType, ')
          ..write('containerId: $containerId, ')
          ..write('title: $title, ')
          ..write('subtitle: $subtitle, ')
          ..write('coverId: $coverId, ')
          ..write('trackIdsJson: $trackIdsJson, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UiCacheEntriesTable extends UiCacheEntries
    with TableInfo<$UiCacheEntriesTable, UiCacheEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UiCacheEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _scopeKeyMeta = const VerificationMeta(
    'scopeKey',
  );
  @override
  late final GeneratedColumn<String> scopeKey = GeneratedColumn<String>(
    'scope_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _cacheKeyMeta = const VerificationMeta(
    'cacheKey',
  );
  @override
  late final GeneratedColumn<String> cacheKey = GeneratedColumn<String>(
    'cache_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _payloadJsonMeta = const VerificationMeta(
    'payloadJson',
  );
  @override
  late final GeneratedColumn<String> payloadJson = GeneratedColumn<String>(
    'payload_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    scopeKey,
    cacheKey,
    payloadJson,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'ui_cache_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<UiCacheEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('scope_key')) {
      context.handle(
        _scopeKeyMeta,
        scopeKey.isAcceptableOrUnknown(data['scope_key']!, _scopeKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_scopeKeyMeta);
    }
    if (data.containsKey('cache_key')) {
      context.handle(
        _cacheKeyMeta,
        cacheKey.isAcceptableOrUnknown(data['cache_key']!, _cacheKeyMeta),
      );
    } else if (isInserting) {
      context.missing(_cacheKeyMeta);
    }
    if (data.containsKey('payload_json')) {
      context.handle(
        _payloadJsonMeta,
        payloadJson.isAcceptableOrUnknown(
          data['payload_json']!,
          _payloadJsonMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_payloadJsonMeta);
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {scopeKey, cacheKey};
  @override
  UiCacheEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UiCacheEntry(
      scopeKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}scope_key'],
      )!,
      cacheKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cache_key'],
      )!,
      payloadJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}payload_json'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $UiCacheEntriesTable createAlias(String alias) {
    return $UiCacheEntriesTable(attachedDatabase, alias);
  }
}

class UiCacheEntry extends DataClass implements Insertable<UiCacheEntry> {
  final String scopeKey;
  final String cacheKey;
  final String payloadJson;
  final DateTime updatedAt;
  const UiCacheEntry({
    required this.scopeKey,
    required this.cacheKey,
    required this.payloadJson,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['scope_key'] = Variable<String>(scopeKey);
    map['cache_key'] = Variable<String>(cacheKey);
    map['payload_json'] = Variable<String>(payloadJson);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  UiCacheEntriesCompanion toCompanion(bool nullToAbsent) {
    return UiCacheEntriesCompanion(
      scopeKey: Value(scopeKey),
      cacheKey: Value(cacheKey),
      payloadJson: Value(payloadJson),
      updatedAt: Value(updatedAt),
    );
  }

  factory UiCacheEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UiCacheEntry(
      scopeKey: serializer.fromJson<String>(json['scopeKey']),
      cacheKey: serializer.fromJson<String>(json['cacheKey']),
      payloadJson: serializer.fromJson<String>(json['payloadJson']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'scopeKey': serializer.toJson<String>(scopeKey),
      'cacheKey': serializer.toJson<String>(cacheKey),
      'payloadJson': serializer.toJson<String>(payloadJson),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  UiCacheEntry copyWith({
    String? scopeKey,
    String? cacheKey,
    String? payloadJson,
    DateTime? updatedAt,
  }) => UiCacheEntry(
    scopeKey: scopeKey ?? this.scopeKey,
    cacheKey: cacheKey ?? this.cacheKey,
    payloadJson: payloadJson ?? this.payloadJson,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  UiCacheEntry copyWithCompanion(UiCacheEntriesCompanion data) {
    return UiCacheEntry(
      scopeKey: data.scopeKey.present ? data.scopeKey.value : this.scopeKey,
      cacheKey: data.cacheKey.present ? data.cacheKey.value : this.cacheKey,
      payloadJson: data.payloadJson.present
          ? data.payloadJson.value
          : this.payloadJson,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UiCacheEntry(')
          ..write('scopeKey: $scopeKey, ')
          ..write('cacheKey: $cacheKey, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(scopeKey, cacheKey, payloadJson, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UiCacheEntry &&
          other.scopeKey == this.scopeKey &&
          other.cacheKey == this.cacheKey &&
          other.payloadJson == this.payloadJson &&
          other.updatedAt == this.updatedAt);
}

class UiCacheEntriesCompanion extends UpdateCompanion<UiCacheEntry> {
  final Value<String> scopeKey;
  final Value<String> cacheKey;
  final Value<String> payloadJson;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const UiCacheEntriesCompanion({
    this.scopeKey = const Value.absent(),
    this.cacheKey = const Value.absent(),
    this.payloadJson = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UiCacheEntriesCompanion.insert({
    required String scopeKey,
    required String cacheKey,
    required String payloadJson,
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : scopeKey = Value(scopeKey),
       cacheKey = Value(cacheKey),
       payloadJson = Value(payloadJson);
  static Insertable<UiCacheEntry> custom({
    Expression<String>? scopeKey,
    Expression<String>? cacheKey,
    Expression<String>? payloadJson,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (scopeKey != null) 'scope_key': scopeKey,
      if (cacheKey != null) 'cache_key': cacheKey,
      if (payloadJson != null) 'payload_json': payloadJson,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UiCacheEntriesCompanion copyWith({
    Value<String>? scopeKey,
    Value<String>? cacheKey,
    Value<String>? payloadJson,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return UiCacheEntriesCompanion(
      scopeKey: scopeKey ?? this.scopeKey,
      cacheKey: cacheKey ?? this.cacheKey,
      payloadJson: payloadJson ?? this.payloadJson,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (scopeKey.present) {
      map['scope_key'] = Variable<String>(scopeKey.value);
    }
    if (cacheKey.present) {
      map['cache_key'] = Variable<String>(cacheKey.value);
    }
    if (payloadJson.present) {
      map['payload_json'] = Variable<String>(payloadJson.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UiCacheEntriesCompanion(')
          ..write('scopeKey: $scopeKey, ')
          ..write('cacheKey: $cacheKey, ')
          ..write('payloadJson: $payloadJson, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PendingScrobblesTable extends PendingScrobbles
    with TableInfo<$PendingScrobblesTable, PendingScrobble> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PendingScrobblesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timestampMsMeta = const VerificationMeta(
    'timestampMs',
  );
  @override
  late final GeneratedColumn<int> timestampMs = GeneratedColumn<int>(
    'timestamp_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _submissionMeta = const VerificationMeta(
    'submission',
  );
  @override
  late final GeneratedColumn<bool> submission = GeneratedColumn<bool>(
    'submission',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("submission" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _createdAtMsMeta = const VerificationMeta(
    'createdAtMs',
  );
  @override
  late final GeneratedColumn<int> createdAtMs = GeneratedColumn<int>(
    'created_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    trackId,
    timestampMs,
    submission,
    createdAtMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pending_scrobbles';
  @override
  VerificationContext validateIntegrity(
    Insertable<PendingScrobble> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('timestamp_ms')) {
      context.handle(
        _timestampMsMeta,
        timestampMs.isAcceptableOrUnknown(
          data['timestamp_ms']!,
          _timestampMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_timestampMsMeta);
    }
    if (data.containsKey('submission')) {
      context.handle(
        _submissionMeta,
        submission.isAcceptableOrUnknown(data['submission']!, _submissionMeta),
      );
    }
    if (data.containsKey('created_at_ms')) {
      context.handle(
        _createdAtMsMeta,
        createdAtMs.isAcceptableOrUnknown(
          data['created_at_ms']!,
          _createdAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_createdAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PendingScrobble map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PendingScrobble(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      timestampMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}timestamp_ms'],
      )!,
      submission: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}submission'],
      )!,
      createdAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}created_at_ms'],
      )!,
    );
  }

  @override
  $PendingScrobblesTable createAlias(String alias) {
    return $PendingScrobblesTable(attachedDatabase, alias);
  }
}

class PendingScrobble extends DataClass implements Insertable<PendingScrobble> {
  final int id;
  final String serverId;
  final String trackId;
  final int timestampMs;
  final bool submission;
  final int createdAtMs;
  const PendingScrobble({
    required this.id,
    required this.serverId,
    required this.trackId,
    required this.timestampMs,
    required this.submission,
    required this.createdAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['server_id'] = Variable<String>(serverId);
    map['track_id'] = Variable<String>(trackId);
    map['timestamp_ms'] = Variable<int>(timestampMs);
    map['submission'] = Variable<bool>(submission);
    map['created_at_ms'] = Variable<int>(createdAtMs);
    return map;
  }

  PendingScrobblesCompanion toCompanion(bool nullToAbsent) {
    return PendingScrobblesCompanion(
      id: Value(id),
      serverId: Value(serverId),
      trackId: Value(trackId),
      timestampMs: Value(timestampMs),
      submission: Value(submission),
      createdAtMs: Value(createdAtMs),
    );
  }

  factory PendingScrobble.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PendingScrobble(
      id: serializer.fromJson<int>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      timestampMs: serializer.fromJson<int>(json['timestampMs']),
      submission: serializer.fromJson<bool>(json['submission']),
      createdAtMs: serializer.fromJson<int>(json['createdAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'serverId': serializer.toJson<String>(serverId),
      'trackId': serializer.toJson<String>(trackId),
      'timestampMs': serializer.toJson<int>(timestampMs),
      'submission': serializer.toJson<bool>(submission),
      'createdAtMs': serializer.toJson<int>(createdAtMs),
    };
  }

  PendingScrobble copyWith({
    int? id,
    String? serverId,
    String? trackId,
    int? timestampMs,
    bool? submission,
    int? createdAtMs,
  }) => PendingScrobble(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    trackId: trackId ?? this.trackId,
    timestampMs: timestampMs ?? this.timestampMs,
    submission: submission ?? this.submission,
    createdAtMs: createdAtMs ?? this.createdAtMs,
  );
  PendingScrobble copyWithCompanion(PendingScrobblesCompanion data) {
    return PendingScrobble(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      timestampMs: data.timestampMs.present
          ? data.timestampMs.value
          : this.timestampMs,
      submission: data.submission.present
          ? data.submission.value
          : this.submission,
      createdAtMs: data.createdAtMs.present
          ? data.createdAtMs.value
          : this.createdAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PendingScrobble(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('timestampMs: $timestampMs, ')
          ..write('submission: $submission, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, serverId, trackId, timestampMs, submission, createdAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PendingScrobble &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.trackId == this.trackId &&
          other.timestampMs == this.timestampMs &&
          other.submission == this.submission &&
          other.createdAtMs == this.createdAtMs);
}

class PendingScrobblesCompanion extends UpdateCompanion<PendingScrobble> {
  final Value<int> id;
  final Value<String> serverId;
  final Value<String> trackId;
  final Value<int> timestampMs;
  final Value<bool> submission;
  final Value<int> createdAtMs;
  const PendingScrobblesCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.timestampMs = const Value.absent(),
    this.submission = const Value.absent(),
    this.createdAtMs = const Value.absent(),
  });
  PendingScrobblesCompanion.insert({
    this.id = const Value.absent(),
    required String serverId,
    required String trackId,
    required int timestampMs,
    this.submission = const Value.absent(),
    required int createdAtMs,
  }) : serverId = Value(serverId),
       trackId = Value(trackId),
       timestampMs = Value(timestampMs),
       createdAtMs = Value(createdAtMs);
  static Insertable<PendingScrobble> custom({
    Expression<int>? id,
    Expression<String>? serverId,
    Expression<String>? trackId,
    Expression<int>? timestampMs,
    Expression<bool>? submission,
    Expression<int>? createdAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (trackId != null) 'track_id': trackId,
      if (timestampMs != null) 'timestamp_ms': timestampMs,
      if (submission != null) 'submission': submission,
      if (createdAtMs != null) 'created_at_ms': createdAtMs,
    });
  }

  PendingScrobblesCompanion copyWith({
    Value<int>? id,
    Value<String>? serverId,
    Value<String>? trackId,
    Value<int>? timestampMs,
    Value<bool>? submission,
    Value<int>? createdAtMs,
  }) {
    return PendingScrobblesCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      trackId: trackId ?? this.trackId,
      timestampMs: timestampMs ?? this.timestampMs,
      submission: submission ?? this.submission,
      createdAtMs: createdAtMs ?? this.createdAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (timestampMs.present) {
      map['timestamp_ms'] = Variable<int>(timestampMs.value);
    }
    if (submission.present) {
      map['submission'] = Variable<bool>(submission.value);
    }
    if (createdAtMs.present) {
      map['created_at_ms'] = Variable<int>(createdAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PendingScrobblesCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('timestampMs: $timestampMs, ')
          ..write('submission: $submission, ')
          ..write('createdAtMs: $createdAtMs')
          ..write(')'))
        .toString();
  }
}

class $LocalFoldersTable extends LocalFolders
    with TableInfo<$LocalFoldersTable, LocalFolder> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalFoldersTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pathMeta = const VerificationMeta('path');
  @override
  late final GeneratedColumn<String> path = GeneratedColumn<String>(
    'path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _enabledMeta = const VerificationMeta(
    'enabled',
  );
  @override
  late final GeneratedColumn<bool> enabled = GeneratedColumn<bool>(
    'enabled',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("enabled" IN (0, 1))',
    ),
    defaultValue: const Constant(true),
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _lastScannedAtMeta = const VerificationMeta(
    'lastScannedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastScannedAt =
      GeneratedColumn<DateTime>(
        'last_scanned_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _trackCountMeta = const VerificationMeta(
    'trackCount',
  );
  @override
  late final GeneratedColumn<int> trackCount = GeneratedColumn<int>(
    'track_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    path,
    enabled,
    addedAt,
    lastScannedAt,
    trackCount,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_folders';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalFolder> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('path')) {
      context.handle(
        _pathMeta,
        path.isAcceptableOrUnknown(data['path']!, _pathMeta),
      );
    } else if (isInserting) {
      context.missing(_pathMeta);
    }
    if (data.containsKey('enabled')) {
      context.handle(
        _enabledMeta,
        enabled.isAcceptableOrUnknown(data['enabled']!, _enabledMeta),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    if (data.containsKey('last_scanned_at')) {
      context.handle(
        _lastScannedAtMeta,
        lastScannedAt.isAcceptableOrUnknown(
          data['last_scanned_at']!,
          _lastScannedAtMeta,
        ),
      );
    }
    if (data.containsKey('track_count')) {
      context.handle(
        _trackCountMeta,
        trackCount.isAcceptableOrUnknown(data['track_count']!, _trackCountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalFolder map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalFolder(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      path: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}path'],
      )!,
      enabled: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}enabled'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      lastScannedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_scanned_at'],
      ),
      trackCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_count'],
      )!,
    );
  }

  @override
  $LocalFoldersTable createAlias(String alias) {
    return $LocalFoldersTable(attachedDatabase, alias);
  }
}

class LocalFolder extends DataClass implements Insertable<LocalFolder> {
  final String id;
  final String name;
  final String path;
  final bool enabled;
  final DateTime addedAt;
  final DateTime? lastScannedAt;
  final int trackCount;
  const LocalFolder({
    required this.id,
    required this.name,
    required this.path,
    required this.enabled,
    required this.addedAt,
    this.lastScannedAt,
    required this.trackCount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['path'] = Variable<String>(path);
    map['enabled'] = Variable<bool>(enabled);
    map['added_at'] = Variable<DateTime>(addedAt);
    if (!nullToAbsent || lastScannedAt != null) {
      map['last_scanned_at'] = Variable<DateTime>(lastScannedAt);
    }
    map['track_count'] = Variable<int>(trackCount);
    return map;
  }

  LocalFoldersCompanion toCompanion(bool nullToAbsent) {
    return LocalFoldersCompanion(
      id: Value(id),
      name: Value(name),
      path: Value(path),
      enabled: Value(enabled),
      addedAt: Value(addedAt),
      lastScannedAt: lastScannedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastScannedAt),
      trackCount: Value(trackCount),
    );
  }

  factory LocalFolder.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalFolder(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      path: serializer.fromJson<String>(json['path']),
      enabled: serializer.fromJson<bool>(json['enabled']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      lastScannedAt: serializer.fromJson<DateTime?>(json['lastScannedAt']),
      trackCount: serializer.fromJson<int>(json['trackCount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'path': serializer.toJson<String>(path),
      'enabled': serializer.toJson<bool>(enabled),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'lastScannedAt': serializer.toJson<DateTime?>(lastScannedAt),
      'trackCount': serializer.toJson<int>(trackCount),
    };
  }

  LocalFolder copyWith({
    String? id,
    String? name,
    String? path,
    bool? enabled,
    DateTime? addedAt,
    Value<DateTime?> lastScannedAt = const Value.absent(),
    int? trackCount,
  }) => LocalFolder(
    id: id ?? this.id,
    name: name ?? this.name,
    path: path ?? this.path,
    enabled: enabled ?? this.enabled,
    addedAt: addedAt ?? this.addedAt,
    lastScannedAt: lastScannedAt.present
        ? lastScannedAt.value
        : this.lastScannedAt,
    trackCount: trackCount ?? this.trackCount,
  );
  LocalFolder copyWithCompanion(LocalFoldersCompanion data) {
    return LocalFolder(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      path: data.path.present ? data.path.value : this.path,
      enabled: data.enabled.present ? data.enabled.value : this.enabled,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      lastScannedAt: data.lastScannedAt.present
          ? data.lastScannedAt.value
          : this.lastScannedAt,
      trackCount: data.trackCount.present
          ? data.trackCount.value
          : this.trackCount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalFolder(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('path: $path, ')
          ..write('enabled: $enabled, ')
          ..write('addedAt: $addedAt, ')
          ..write('lastScannedAt: $lastScannedAt, ')
          ..write('trackCount: $trackCount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, path, enabled, addedAt, lastScannedAt, trackCount);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalFolder &&
          other.id == this.id &&
          other.name == this.name &&
          other.path == this.path &&
          other.enabled == this.enabled &&
          other.addedAt == this.addedAt &&
          other.lastScannedAt == this.lastScannedAt &&
          other.trackCount == this.trackCount);
}

class LocalFoldersCompanion extends UpdateCompanion<LocalFolder> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> path;
  final Value<bool> enabled;
  final Value<DateTime> addedAt;
  final Value<DateTime?> lastScannedAt;
  final Value<int> trackCount;
  final Value<int> rowid;
  const LocalFoldersCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.path = const Value.absent(),
    this.enabled = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.lastScannedAt = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalFoldersCompanion.insert({
    required String id,
    required String name,
    required String path,
    this.enabled = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.lastScannedAt = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name),
       path = Value(path);
  static Insertable<LocalFolder> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? path,
    Expression<bool>? enabled,
    Expression<DateTime>? addedAt,
    Expression<DateTime>? lastScannedAt,
    Expression<int>? trackCount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (path != null) 'path': path,
      if (enabled != null) 'enabled': enabled,
      if (addedAt != null) 'added_at': addedAt,
      if (lastScannedAt != null) 'last_scanned_at': lastScannedAt,
      if (trackCount != null) 'track_count': trackCount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalFoldersCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? path,
    Value<bool>? enabled,
    Value<DateTime>? addedAt,
    Value<DateTime?>? lastScannedAt,
    Value<int>? trackCount,
    Value<int>? rowid,
  }) {
    return LocalFoldersCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      path: path ?? this.path,
      enabled: enabled ?? this.enabled,
      addedAt: addedAt ?? this.addedAt,
      lastScannedAt: lastScannedAt ?? this.lastScannedAt,
      trackCount: trackCount ?? this.trackCount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (path.present) {
      map['path'] = Variable<String>(path.value);
    }
    if (enabled.present) {
      map['enabled'] = Variable<bool>(enabled.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (lastScannedAt.present) {
      map['last_scanned_at'] = Variable<DateTime>(lastScannedAt.value);
    }
    if (trackCount.present) {
      map['track_count'] = Variable<int>(trackCount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalFoldersCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('path: $path, ')
          ..write('enabled: $enabled, ')
          ..write('addedAt: $addedAt, ')
          ..write('lastScannedAt: $lastScannedAt, ')
          ..write('trackCount: $trackCount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalTracksTable extends LocalTracks
    with TableInfo<$LocalTracksTable, LocalTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _folderIdMeta = const VerificationMeta(
    'folderId',
  );
  @override
  late final GeneratedColumn<String> folderId = GeneratedColumn<String>(
    'folder_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _relativePathMeta = const VerificationMeta(
    'relativePath',
  );
  @override
  late final GeneratedColumn<String> relativePath = GeneratedColumn<String>(
    'relative_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _fileSizeMeta = const VerificationMeta(
    'fileSize',
  );
  @override
  late final GeneratedColumn<int> fileSize = GeneratedColumn<int>(
    'file_size',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _modifiedAtMsMeta = const VerificationMeta(
    'modifiedAtMs',
  );
  @override
  late final GeneratedColumn<int> modifiedAtMs = GeneratedColumn<int>(
    'modified_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistMeta = const VerificationMeta('artist');
  @override
  late final GeneratedColumn<String> artist = GeneratedColumn<String>(
    'artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _albumArtistMeta = const VerificationMeta(
    'albumArtist',
  );
  @override
  late final GeneratedColumn<String> albumArtist = GeneratedColumn<String>(
    'album_artist',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _albumMeta = const VerificationMeta('album');
  @override
  late final GeneratedColumn<String> album = GeneratedColumn<String>(
    'album',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _genreMeta = const VerificationMeta('genre');
  @override
  late final GeneratedColumn<String> genre = GeneratedColumn<String>(
    'genre',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _trackNumberMeta = const VerificationMeta(
    'trackNumber',
  );
  @override
  late final GeneratedColumn<int> trackNumber = GeneratedColumn<int>(
    'track_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _discNumberMeta = const VerificationMeta(
    'discNumber',
  );
  @override
  late final GeneratedColumn<int> discNumber = GeneratedColumn<int>(
    'disc_number',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationSecMeta = const VerificationMeta(
    'durationSec',
  );
  @override
  late final GeneratedColumn<int> durationSec = GeneratedColumn<int>(
    'duration_sec',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _bitRateMeta = const VerificationMeta(
    'bitRate',
  );
  @override
  late final GeneratedColumn<int> bitRate = GeneratedColumn<int>(
    'bit_rate',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _sampleRateMeta = const VerificationMeta(
    'sampleRate',
  );
  @override
  late final GeneratedColumn<int> sampleRate = GeneratedColumn<int>(
    'sample_rate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bitDepthMeta = const VerificationMeta(
    'bitDepth',
  );
  @override
  late final GeneratedColumn<int> bitDepth = GeneratedColumn<int>(
    'bit_depth',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _channelsMeta = const VerificationMeta(
    'channels',
  );
  @override
  late final GeneratedColumn<int> channels = GeneratedColumn<int>(
    'channels',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _suffixMeta = const VerificationMeta('suffix');
  @override
  late final GeneratedColumn<String> suffix = GeneratedColumn<String>(
    'suffix',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _contentTypeMeta = const VerificationMeta(
    'contentType',
  );
  @override
  late final GeneratedColumn<String> contentType = GeneratedColumn<String>(
    'content_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _rgTrackGainMeta = const VerificationMeta(
    'rgTrackGain',
  );
  @override
  late final GeneratedColumn<double> rgTrackGain = GeneratedColumn<double>(
    'rg_track_gain',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rgAlbumGainMeta = const VerificationMeta(
    'rgAlbumGain',
  );
  @override
  late final GeneratedColumn<double> rgAlbumGain = GeneratedColumn<double>(
    'rg_album_gain',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rgTrackPeakMeta = const VerificationMeta(
    'rgTrackPeak',
  );
  @override
  late final GeneratedColumn<double> rgTrackPeak = GeneratedColumn<double>(
    'rg_track_peak',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _rgAlbumPeakMeta = const VerificationMeta(
    'rgAlbumPeak',
  );
  @override
  late final GeneratedColumn<double> rgAlbumPeak = GeneratedColumn<double>(
    'rg_album_peak',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _coverIdMeta = const VerificationMeta(
    'coverId',
  );
  @override
  late final GeneratedColumn<String> coverId = GeneratedColumn<String>(
    'cover_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _coverPathMeta = const VerificationMeta(
    'coverPath',
  );
  @override
  late final GeneratedColumn<String> coverPath = GeneratedColumn<String>(
    'cover_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _embeddedLyricsMeta = const VerificationMeta(
    'embeddedLyrics',
  );
  @override
  late final GeneratedColumn<String> embeddedLyrics = GeneratedColumn<String>(
    'embedded_lyrics',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _starredMeta = const VerificationMeta(
    'starred',
  );
  @override
  late final GeneratedColumn<bool> starred = GeneratedColumn<bool>(
    'starred',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("starred" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _starredAtMeta = const VerificationMeta(
    'starredAt',
  );
  @override
  late final GeneratedColumn<DateTime> starredAt = GeneratedColumn<DateTime>(
    'starred_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _userRatingMeta = const VerificationMeta(
    'userRating',
  );
  @override
  late final GeneratedColumn<int> userRating = GeneratedColumn<int>(
    'user_rating',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _playCountMeta = const VerificationMeta(
    'playCount',
  );
  @override
  late final GeneratedColumn<int> playCount = GeneratedColumn<int>(
    'play_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastPlayedAt = GeneratedColumn<DateTime>(
    'last_played_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    folderId,
    filePath,
    relativePath,
    fileSize,
    modifiedAtMs,
    title,
    artist,
    albumArtist,
    album,
    artistId,
    albumId,
    genre,
    year,
    trackNumber,
    discNumber,
    durationSec,
    bitRate,
    sampleRate,
    bitDepth,
    channels,
    suffix,
    contentType,
    rgTrackGain,
    rgAlbumGain,
    rgTrackPeak,
    rgAlbumPeak,
    coverId,
    coverPath,
    embeddedLyrics,
    starred,
    starredAt,
    userRating,
    playCount,
    lastPlayedAt,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('folder_id')) {
      context.handle(
        _folderIdMeta,
        folderId.isAcceptableOrUnknown(data['folder_id']!, _folderIdMeta),
      );
    } else if (isInserting) {
      context.missing(_folderIdMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('relative_path')) {
      context.handle(
        _relativePathMeta,
        relativePath.isAcceptableOrUnknown(
          data['relative_path']!,
          _relativePathMeta,
        ),
      );
    }
    if (data.containsKey('file_size')) {
      context.handle(
        _fileSizeMeta,
        fileSize.isAcceptableOrUnknown(data['file_size']!, _fileSizeMeta),
      );
    }
    if (data.containsKey('modified_at_ms')) {
      context.handle(
        _modifiedAtMsMeta,
        modifiedAtMs.isAcceptableOrUnknown(
          data['modified_at_ms']!,
          _modifiedAtMsMeta,
        ),
      );
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('artist')) {
      context.handle(
        _artistMeta,
        artist.isAcceptableOrUnknown(data['artist']!, _artistMeta),
      );
    }
    if (data.containsKey('album_artist')) {
      context.handle(
        _albumArtistMeta,
        albumArtist.isAcceptableOrUnknown(
          data['album_artist']!,
          _albumArtistMeta,
        ),
      );
    }
    if (data.containsKey('album')) {
      context.handle(
        _albumMeta,
        album.isAcceptableOrUnknown(data['album']!, _albumMeta),
      );
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('genre')) {
      context.handle(
        _genreMeta,
        genre.isAcceptableOrUnknown(data['genre']!, _genreMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('track_number')) {
      context.handle(
        _trackNumberMeta,
        trackNumber.isAcceptableOrUnknown(
          data['track_number']!,
          _trackNumberMeta,
        ),
      );
    }
    if (data.containsKey('disc_number')) {
      context.handle(
        _discNumberMeta,
        discNumber.isAcceptableOrUnknown(data['disc_number']!, _discNumberMeta),
      );
    }
    if (data.containsKey('duration_sec')) {
      context.handle(
        _durationSecMeta,
        durationSec.isAcceptableOrUnknown(
          data['duration_sec']!,
          _durationSecMeta,
        ),
      );
    }
    if (data.containsKey('bit_rate')) {
      context.handle(
        _bitRateMeta,
        bitRate.isAcceptableOrUnknown(data['bit_rate']!, _bitRateMeta),
      );
    }
    if (data.containsKey('sample_rate')) {
      context.handle(
        _sampleRateMeta,
        sampleRate.isAcceptableOrUnknown(data['sample_rate']!, _sampleRateMeta),
      );
    }
    if (data.containsKey('bit_depth')) {
      context.handle(
        _bitDepthMeta,
        bitDepth.isAcceptableOrUnknown(data['bit_depth']!, _bitDepthMeta),
      );
    }
    if (data.containsKey('channels')) {
      context.handle(
        _channelsMeta,
        channels.isAcceptableOrUnknown(data['channels']!, _channelsMeta),
      );
    }
    if (data.containsKey('suffix')) {
      context.handle(
        _suffixMeta,
        suffix.isAcceptableOrUnknown(data['suffix']!, _suffixMeta),
      );
    }
    if (data.containsKey('content_type')) {
      context.handle(
        _contentTypeMeta,
        contentType.isAcceptableOrUnknown(
          data['content_type']!,
          _contentTypeMeta,
        ),
      );
    }
    if (data.containsKey('rg_track_gain')) {
      context.handle(
        _rgTrackGainMeta,
        rgTrackGain.isAcceptableOrUnknown(
          data['rg_track_gain']!,
          _rgTrackGainMeta,
        ),
      );
    }
    if (data.containsKey('rg_album_gain')) {
      context.handle(
        _rgAlbumGainMeta,
        rgAlbumGain.isAcceptableOrUnknown(
          data['rg_album_gain']!,
          _rgAlbumGainMeta,
        ),
      );
    }
    if (data.containsKey('rg_track_peak')) {
      context.handle(
        _rgTrackPeakMeta,
        rgTrackPeak.isAcceptableOrUnknown(
          data['rg_track_peak']!,
          _rgTrackPeakMeta,
        ),
      );
    }
    if (data.containsKey('rg_album_peak')) {
      context.handle(
        _rgAlbumPeakMeta,
        rgAlbumPeak.isAcceptableOrUnknown(
          data['rg_album_peak']!,
          _rgAlbumPeakMeta,
        ),
      );
    }
    if (data.containsKey('cover_id')) {
      context.handle(
        _coverIdMeta,
        coverId.isAcceptableOrUnknown(data['cover_id']!, _coverIdMeta),
      );
    }
    if (data.containsKey('cover_path')) {
      context.handle(
        _coverPathMeta,
        coverPath.isAcceptableOrUnknown(data['cover_path']!, _coverPathMeta),
      );
    }
    if (data.containsKey('embedded_lyrics')) {
      context.handle(
        _embeddedLyricsMeta,
        embeddedLyrics.isAcceptableOrUnknown(
          data['embedded_lyrics']!,
          _embeddedLyricsMeta,
        ),
      );
    }
    if (data.containsKey('starred')) {
      context.handle(
        _starredMeta,
        starred.isAcceptableOrUnknown(data['starred']!, _starredMeta),
      );
    }
    if (data.containsKey('starred_at')) {
      context.handle(
        _starredAtMeta,
        starredAt.isAcceptableOrUnknown(data['starred_at']!, _starredAtMeta),
      );
    }
    if (data.containsKey('user_rating')) {
      context.handle(
        _userRatingMeta,
        userRating.isAcceptableOrUnknown(data['user_rating']!, _userRatingMeta),
      );
    }
    if (data.containsKey('play_count')) {
      context.handle(
        _playCountMeta,
        playCount.isAcceptableOrUnknown(data['play_count']!, _playCountMeta),
      );
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTrack(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      folderId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_id'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      relativePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}relative_path'],
      )!,
      fileSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size'],
      )!,
      modifiedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}modified_at_ms'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      artist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist'],
      )!,
      albumArtist: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_artist'],
      )!,
      album: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album'],
      )!,
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      )!,
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      )!,
      genre: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genre'],
      )!,
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      )!,
      trackNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_number'],
      )!,
      discNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}disc_number'],
      )!,
      durationSec: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_sec'],
      )!,
      bitRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bit_rate'],
      )!,
      sampleRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_rate'],
      ),
      bitDepth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bit_depth'],
      ),
      channels: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}channels'],
      ),
      suffix: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}suffix'],
      )!,
      contentType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}content_type'],
      )!,
      rgTrackGain: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rg_track_gain'],
      ),
      rgAlbumGain: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rg_album_gain'],
      ),
      rgTrackPeak: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rg_track_peak'],
      ),
      rgAlbumPeak: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}rg_album_peak'],
      ),
      coverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_id'],
      )!,
      coverPath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}cover_path'],
      ),
      embeddedLyrics: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}embedded_lyrics'],
      ),
      starred: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}starred'],
      )!,
      starredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}starred_at'],
      ),
      userRating: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}user_rating'],
      )!,
      playCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}play_count'],
      )!,
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_played_at'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $LocalTracksTable createAlias(String alias) {
    return $LocalTracksTable(attachedDatabase, alias);
  }
}

class LocalTrack extends DataClass implements Insertable<LocalTrack> {
  final String id;
  final String folderId;
  final String filePath;
  final String relativePath;
  final int fileSize;
  final int modifiedAtMs;
  final String title;
  final String artist;
  final String albumArtist;
  final String album;
  final String artistId;
  final String albumId;
  final String genre;
  final int year;
  final int trackNumber;
  final int discNumber;
  final int durationSec;
  final int bitRate;
  final int? sampleRate;
  final int? bitDepth;
  final int? channels;
  final String suffix;
  final String contentType;
  final double? rgTrackGain;
  final double? rgAlbumGain;
  final double? rgTrackPeak;
  final double? rgAlbumPeak;
  final String coverId;
  final String? coverPath;
  final String? embeddedLyrics;
  final bool starred;
  final DateTime? starredAt;
  final int userRating;
  final int playCount;
  final DateTime? lastPlayedAt;
  final DateTime addedAt;
  const LocalTrack({
    required this.id,
    required this.folderId,
    required this.filePath,
    required this.relativePath,
    required this.fileSize,
    required this.modifiedAtMs,
    required this.title,
    required this.artist,
    required this.albumArtist,
    required this.album,
    required this.artistId,
    required this.albumId,
    required this.genre,
    required this.year,
    required this.trackNumber,
    required this.discNumber,
    required this.durationSec,
    required this.bitRate,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    required this.suffix,
    required this.contentType,
    this.rgTrackGain,
    this.rgAlbumGain,
    this.rgTrackPeak,
    this.rgAlbumPeak,
    required this.coverId,
    this.coverPath,
    this.embeddedLyrics,
    required this.starred,
    this.starredAt,
    required this.userRating,
    required this.playCount,
    this.lastPlayedAt,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['folder_id'] = Variable<String>(folderId);
    map['file_path'] = Variable<String>(filePath);
    map['relative_path'] = Variable<String>(relativePath);
    map['file_size'] = Variable<int>(fileSize);
    map['modified_at_ms'] = Variable<int>(modifiedAtMs);
    map['title'] = Variable<String>(title);
    map['artist'] = Variable<String>(artist);
    map['album_artist'] = Variable<String>(albumArtist);
    map['album'] = Variable<String>(album);
    map['artist_id'] = Variable<String>(artistId);
    map['album_id'] = Variable<String>(albumId);
    map['genre'] = Variable<String>(genre);
    map['year'] = Variable<int>(year);
    map['track_number'] = Variable<int>(trackNumber);
    map['disc_number'] = Variable<int>(discNumber);
    map['duration_sec'] = Variable<int>(durationSec);
    map['bit_rate'] = Variable<int>(bitRate);
    if (!nullToAbsent || sampleRate != null) {
      map['sample_rate'] = Variable<int>(sampleRate);
    }
    if (!nullToAbsent || bitDepth != null) {
      map['bit_depth'] = Variable<int>(bitDepth);
    }
    if (!nullToAbsent || channels != null) {
      map['channels'] = Variable<int>(channels);
    }
    map['suffix'] = Variable<String>(suffix);
    map['content_type'] = Variable<String>(contentType);
    if (!nullToAbsent || rgTrackGain != null) {
      map['rg_track_gain'] = Variable<double>(rgTrackGain);
    }
    if (!nullToAbsent || rgAlbumGain != null) {
      map['rg_album_gain'] = Variable<double>(rgAlbumGain);
    }
    if (!nullToAbsent || rgTrackPeak != null) {
      map['rg_track_peak'] = Variable<double>(rgTrackPeak);
    }
    if (!nullToAbsent || rgAlbumPeak != null) {
      map['rg_album_peak'] = Variable<double>(rgAlbumPeak);
    }
    map['cover_id'] = Variable<String>(coverId);
    if (!nullToAbsent || coverPath != null) {
      map['cover_path'] = Variable<String>(coverPath);
    }
    if (!nullToAbsent || embeddedLyrics != null) {
      map['embedded_lyrics'] = Variable<String>(embeddedLyrics);
    }
    map['starred'] = Variable<bool>(starred);
    if (!nullToAbsent || starredAt != null) {
      map['starred_at'] = Variable<DateTime>(starredAt);
    }
    map['user_rating'] = Variable<int>(userRating);
    map['play_count'] = Variable<int>(playCount);
    if (!nullToAbsent || lastPlayedAt != null) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  LocalTracksCompanion toCompanion(bool nullToAbsent) {
    return LocalTracksCompanion(
      id: Value(id),
      folderId: Value(folderId),
      filePath: Value(filePath),
      relativePath: Value(relativePath),
      fileSize: Value(fileSize),
      modifiedAtMs: Value(modifiedAtMs),
      title: Value(title),
      artist: Value(artist),
      albumArtist: Value(albumArtist),
      album: Value(album),
      artistId: Value(artistId),
      albumId: Value(albumId),
      genre: Value(genre),
      year: Value(year),
      trackNumber: Value(trackNumber),
      discNumber: Value(discNumber),
      durationSec: Value(durationSec),
      bitRate: Value(bitRate),
      sampleRate: sampleRate == null && nullToAbsent
          ? const Value.absent()
          : Value(sampleRate),
      bitDepth: bitDepth == null && nullToAbsent
          ? const Value.absent()
          : Value(bitDepth),
      channels: channels == null && nullToAbsent
          ? const Value.absent()
          : Value(channels),
      suffix: Value(suffix),
      contentType: Value(contentType),
      rgTrackGain: rgTrackGain == null && nullToAbsent
          ? const Value.absent()
          : Value(rgTrackGain),
      rgAlbumGain: rgAlbumGain == null && nullToAbsent
          ? const Value.absent()
          : Value(rgAlbumGain),
      rgTrackPeak: rgTrackPeak == null && nullToAbsent
          ? const Value.absent()
          : Value(rgTrackPeak),
      rgAlbumPeak: rgAlbumPeak == null && nullToAbsent
          ? const Value.absent()
          : Value(rgAlbumPeak),
      coverId: Value(coverId),
      coverPath: coverPath == null && nullToAbsent
          ? const Value.absent()
          : Value(coverPath),
      embeddedLyrics: embeddedLyrics == null && nullToAbsent
          ? const Value.absent()
          : Value(embeddedLyrics),
      starred: Value(starred),
      starredAt: starredAt == null && nullToAbsent
          ? const Value.absent()
          : Value(starredAt),
      userRating: Value(userRating),
      playCount: Value(playCount),
      lastPlayedAt: lastPlayedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastPlayedAt),
      addedAt: Value(addedAt),
    );
  }

  factory LocalTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTrack(
      id: serializer.fromJson<String>(json['id']),
      folderId: serializer.fromJson<String>(json['folderId']),
      filePath: serializer.fromJson<String>(json['filePath']),
      relativePath: serializer.fromJson<String>(json['relativePath']),
      fileSize: serializer.fromJson<int>(json['fileSize']),
      modifiedAtMs: serializer.fromJson<int>(json['modifiedAtMs']),
      title: serializer.fromJson<String>(json['title']),
      artist: serializer.fromJson<String>(json['artist']),
      albumArtist: serializer.fromJson<String>(json['albumArtist']),
      album: serializer.fromJson<String>(json['album']),
      artistId: serializer.fromJson<String>(json['artistId']),
      albumId: serializer.fromJson<String>(json['albumId']),
      genre: serializer.fromJson<String>(json['genre']),
      year: serializer.fromJson<int>(json['year']),
      trackNumber: serializer.fromJson<int>(json['trackNumber']),
      discNumber: serializer.fromJson<int>(json['discNumber']),
      durationSec: serializer.fromJson<int>(json['durationSec']),
      bitRate: serializer.fromJson<int>(json['bitRate']),
      sampleRate: serializer.fromJson<int?>(json['sampleRate']),
      bitDepth: serializer.fromJson<int?>(json['bitDepth']),
      channels: serializer.fromJson<int?>(json['channels']),
      suffix: serializer.fromJson<String>(json['suffix']),
      contentType: serializer.fromJson<String>(json['contentType']),
      rgTrackGain: serializer.fromJson<double?>(json['rgTrackGain']),
      rgAlbumGain: serializer.fromJson<double?>(json['rgAlbumGain']),
      rgTrackPeak: serializer.fromJson<double?>(json['rgTrackPeak']),
      rgAlbumPeak: serializer.fromJson<double?>(json['rgAlbumPeak']),
      coverId: serializer.fromJson<String>(json['coverId']),
      coverPath: serializer.fromJson<String?>(json['coverPath']),
      embeddedLyrics: serializer.fromJson<String?>(json['embeddedLyrics']),
      starred: serializer.fromJson<bool>(json['starred']),
      starredAt: serializer.fromJson<DateTime?>(json['starredAt']),
      userRating: serializer.fromJson<int>(json['userRating']),
      playCount: serializer.fromJson<int>(json['playCount']),
      lastPlayedAt: serializer.fromJson<DateTime?>(json['lastPlayedAt']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'folderId': serializer.toJson<String>(folderId),
      'filePath': serializer.toJson<String>(filePath),
      'relativePath': serializer.toJson<String>(relativePath),
      'fileSize': serializer.toJson<int>(fileSize),
      'modifiedAtMs': serializer.toJson<int>(modifiedAtMs),
      'title': serializer.toJson<String>(title),
      'artist': serializer.toJson<String>(artist),
      'albumArtist': serializer.toJson<String>(albumArtist),
      'album': serializer.toJson<String>(album),
      'artistId': serializer.toJson<String>(artistId),
      'albumId': serializer.toJson<String>(albumId),
      'genre': serializer.toJson<String>(genre),
      'year': serializer.toJson<int>(year),
      'trackNumber': serializer.toJson<int>(trackNumber),
      'discNumber': serializer.toJson<int>(discNumber),
      'durationSec': serializer.toJson<int>(durationSec),
      'bitRate': serializer.toJson<int>(bitRate),
      'sampleRate': serializer.toJson<int?>(sampleRate),
      'bitDepth': serializer.toJson<int?>(bitDepth),
      'channels': serializer.toJson<int?>(channels),
      'suffix': serializer.toJson<String>(suffix),
      'contentType': serializer.toJson<String>(contentType),
      'rgTrackGain': serializer.toJson<double?>(rgTrackGain),
      'rgAlbumGain': serializer.toJson<double?>(rgAlbumGain),
      'rgTrackPeak': serializer.toJson<double?>(rgTrackPeak),
      'rgAlbumPeak': serializer.toJson<double?>(rgAlbumPeak),
      'coverId': serializer.toJson<String>(coverId),
      'coverPath': serializer.toJson<String?>(coverPath),
      'embeddedLyrics': serializer.toJson<String?>(embeddedLyrics),
      'starred': serializer.toJson<bool>(starred),
      'starredAt': serializer.toJson<DateTime?>(starredAt),
      'userRating': serializer.toJson<int>(userRating),
      'playCount': serializer.toJson<int>(playCount),
      'lastPlayedAt': serializer.toJson<DateTime?>(lastPlayedAt),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  LocalTrack copyWith({
    String? id,
    String? folderId,
    String? filePath,
    String? relativePath,
    int? fileSize,
    int? modifiedAtMs,
    String? title,
    String? artist,
    String? albumArtist,
    String? album,
    String? artistId,
    String? albumId,
    String? genre,
    int? year,
    int? trackNumber,
    int? discNumber,
    int? durationSec,
    int? bitRate,
    Value<int?> sampleRate = const Value.absent(),
    Value<int?> bitDepth = const Value.absent(),
    Value<int?> channels = const Value.absent(),
    String? suffix,
    String? contentType,
    Value<double?> rgTrackGain = const Value.absent(),
    Value<double?> rgAlbumGain = const Value.absent(),
    Value<double?> rgTrackPeak = const Value.absent(),
    Value<double?> rgAlbumPeak = const Value.absent(),
    String? coverId,
    Value<String?> coverPath = const Value.absent(),
    Value<String?> embeddedLyrics = const Value.absent(),
    bool? starred,
    Value<DateTime?> starredAt = const Value.absent(),
    int? userRating,
    int? playCount,
    Value<DateTime?> lastPlayedAt = const Value.absent(),
    DateTime? addedAt,
  }) => LocalTrack(
    id: id ?? this.id,
    folderId: folderId ?? this.folderId,
    filePath: filePath ?? this.filePath,
    relativePath: relativePath ?? this.relativePath,
    fileSize: fileSize ?? this.fileSize,
    modifiedAtMs: modifiedAtMs ?? this.modifiedAtMs,
    title: title ?? this.title,
    artist: artist ?? this.artist,
    albumArtist: albumArtist ?? this.albumArtist,
    album: album ?? this.album,
    artistId: artistId ?? this.artistId,
    albumId: albumId ?? this.albumId,
    genre: genre ?? this.genre,
    year: year ?? this.year,
    trackNumber: trackNumber ?? this.trackNumber,
    discNumber: discNumber ?? this.discNumber,
    durationSec: durationSec ?? this.durationSec,
    bitRate: bitRate ?? this.bitRate,
    sampleRate: sampleRate.present ? sampleRate.value : this.sampleRate,
    bitDepth: bitDepth.present ? bitDepth.value : this.bitDepth,
    channels: channels.present ? channels.value : this.channels,
    suffix: suffix ?? this.suffix,
    contentType: contentType ?? this.contentType,
    rgTrackGain: rgTrackGain.present ? rgTrackGain.value : this.rgTrackGain,
    rgAlbumGain: rgAlbumGain.present ? rgAlbumGain.value : this.rgAlbumGain,
    rgTrackPeak: rgTrackPeak.present ? rgTrackPeak.value : this.rgTrackPeak,
    rgAlbumPeak: rgAlbumPeak.present ? rgAlbumPeak.value : this.rgAlbumPeak,
    coverId: coverId ?? this.coverId,
    coverPath: coverPath.present ? coverPath.value : this.coverPath,
    embeddedLyrics: embeddedLyrics.present
        ? embeddedLyrics.value
        : this.embeddedLyrics,
    starred: starred ?? this.starred,
    starredAt: starredAt.present ? starredAt.value : this.starredAt,
    userRating: userRating ?? this.userRating,
    playCount: playCount ?? this.playCount,
    lastPlayedAt: lastPlayedAt.present ? lastPlayedAt.value : this.lastPlayedAt,
    addedAt: addedAt ?? this.addedAt,
  );
  LocalTrack copyWithCompanion(LocalTracksCompanion data) {
    return LocalTrack(
      id: data.id.present ? data.id.value : this.id,
      folderId: data.folderId.present ? data.folderId.value : this.folderId,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      relativePath: data.relativePath.present
          ? data.relativePath.value
          : this.relativePath,
      fileSize: data.fileSize.present ? data.fileSize.value : this.fileSize,
      modifiedAtMs: data.modifiedAtMs.present
          ? data.modifiedAtMs.value
          : this.modifiedAtMs,
      title: data.title.present ? data.title.value : this.title,
      artist: data.artist.present ? data.artist.value : this.artist,
      albumArtist: data.albumArtist.present
          ? data.albumArtist.value
          : this.albumArtist,
      album: data.album.present ? data.album.value : this.album,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      genre: data.genre.present ? data.genre.value : this.genre,
      year: data.year.present ? data.year.value : this.year,
      trackNumber: data.trackNumber.present
          ? data.trackNumber.value
          : this.trackNumber,
      discNumber: data.discNumber.present
          ? data.discNumber.value
          : this.discNumber,
      durationSec: data.durationSec.present
          ? data.durationSec.value
          : this.durationSec,
      bitRate: data.bitRate.present ? data.bitRate.value : this.bitRate,
      sampleRate: data.sampleRate.present
          ? data.sampleRate.value
          : this.sampleRate,
      bitDepth: data.bitDepth.present ? data.bitDepth.value : this.bitDepth,
      channels: data.channels.present ? data.channels.value : this.channels,
      suffix: data.suffix.present ? data.suffix.value : this.suffix,
      contentType: data.contentType.present
          ? data.contentType.value
          : this.contentType,
      rgTrackGain: data.rgTrackGain.present
          ? data.rgTrackGain.value
          : this.rgTrackGain,
      rgAlbumGain: data.rgAlbumGain.present
          ? data.rgAlbumGain.value
          : this.rgAlbumGain,
      rgTrackPeak: data.rgTrackPeak.present
          ? data.rgTrackPeak.value
          : this.rgTrackPeak,
      rgAlbumPeak: data.rgAlbumPeak.present
          ? data.rgAlbumPeak.value
          : this.rgAlbumPeak,
      coverId: data.coverId.present ? data.coverId.value : this.coverId,
      coverPath: data.coverPath.present ? data.coverPath.value : this.coverPath,
      embeddedLyrics: data.embeddedLyrics.present
          ? data.embeddedLyrics.value
          : this.embeddedLyrics,
      starred: data.starred.present ? data.starred.value : this.starred,
      starredAt: data.starredAt.present ? data.starredAt.value : this.starredAt,
      userRating: data.userRating.present
          ? data.userRating.value
          : this.userRating,
      playCount: data.playCount.present ? data.playCount.value : this.playCount,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTrack(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('filePath: $filePath, ')
          ..write('relativePath: $relativePath, ')
          ..write('fileSize: $fileSize, ')
          ..write('modifiedAtMs: $modifiedAtMs, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('albumArtist: $albumArtist, ')
          ..write('album: $album, ')
          ..write('artistId: $artistId, ')
          ..write('albumId: $albumId, ')
          ..write('genre: $genre, ')
          ..write('year: $year, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('durationSec: $durationSec, ')
          ..write('bitRate: $bitRate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('bitDepth: $bitDepth, ')
          ..write('channels: $channels, ')
          ..write('suffix: $suffix, ')
          ..write('contentType: $contentType, ')
          ..write('rgTrackGain: $rgTrackGain, ')
          ..write('rgAlbumGain: $rgAlbumGain, ')
          ..write('rgTrackPeak: $rgTrackPeak, ')
          ..write('rgAlbumPeak: $rgAlbumPeak, ')
          ..write('coverId: $coverId, ')
          ..write('coverPath: $coverPath, ')
          ..write('embeddedLyrics: $embeddedLyrics, ')
          ..write('starred: $starred, ')
          ..write('starredAt: $starredAt, ')
          ..write('userRating: $userRating, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    folderId,
    filePath,
    relativePath,
    fileSize,
    modifiedAtMs,
    title,
    artist,
    albumArtist,
    album,
    artistId,
    albumId,
    genre,
    year,
    trackNumber,
    discNumber,
    durationSec,
    bitRate,
    sampleRate,
    bitDepth,
    channels,
    suffix,
    contentType,
    rgTrackGain,
    rgAlbumGain,
    rgTrackPeak,
    rgAlbumPeak,
    coverId,
    coverPath,
    embeddedLyrics,
    starred,
    starredAt,
    userRating,
    playCount,
    lastPlayedAt,
    addedAt,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTrack &&
          other.id == this.id &&
          other.folderId == this.folderId &&
          other.filePath == this.filePath &&
          other.relativePath == this.relativePath &&
          other.fileSize == this.fileSize &&
          other.modifiedAtMs == this.modifiedAtMs &&
          other.title == this.title &&
          other.artist == this.artist &&
          other.albumArtist == this.albumArtist &&
          other.album == this.album &&
          other.artistId == this.artistId &&
          other.albumId == this.albumId &&
          other.genre == this.genre &&
          other.year == this.year &&
          other.trackNumber == this.trackNumber &&
          other.discNumber == this.discNumber &&
          other.durationSec == this.durationSec &&
          other.bitRate == this.bitRate &&
          other.sampleRate == this.sampleRate &&
          other.bitDepth == this.bitDepth &&
          other.channels == this.channels &&
          other.suffix == this.suffix &&
          other.contentType == this.contentType &&
          other.rgTrackGain == this.rgTrackGain &&
          other.rgAlbumGain == this.rgAlbumGain &&
          other.rgTrackPeak == this.rgTrackPeak &&
          other.rgAlbumPeak == this.rgAlbumPeak &&
          other.coverId == this.coverId &&
          other.coverPath == this.coverPath &&
          other.embeddedLyrics == this.embeddedLyrics &&
          other.starred == this.starred &&
          other.starredAt == this.starredAt &&
          other.userRating == this.userRating &&
          other.playCount == this.playCount &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.addedAt == this.addedAt);
}

class LocalTracksCompanion extends UpdateCompanion<LocalTrack> {
  final Value<String> id;
  final Value<String> folderId;
  final Value<String> filePath;
  final Value<String> relativePath;
  final Value<int> fileSize;
  final Value<int> modifiedAtMs;
  final Value<String> title;
  final Value<String> artist;
  final Value<String> albumArtist;
  final Value<String> album;
  final Value<String> artistId;
  final Value<String> albumId;
  final Value<String> genre;
  final Value<int> year;
  final Value<int> trackNumber;
  final Value<int> discNumber;
  final Value<int> durationSec;
  final Value<int> bitRate;
  final Value<int?> sampleRate;
  final Value<int?> bitDepth;
  final Value<int?> channels;
  final Value<String> suffix;
  final Value<String> contentType;
  final Value<double?> rgTrackGain;
  final Value<double?> rgAlbumGain;
  final Value<double?> rgTrackPeak;
  final Value<double?> rgAlbumPeak;
  final Value<String> coverId;
  final Value<String?> coverPath;
  final Value<String?> embeddedLyrics;
  final Value<bool> starred;
  final Value<DateTime?> starredAt;
  final Value<int> userRating;
  final Value<int> playCount;
  final Value<DateTime?> lastPlayedAt;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const LocalTracksCompanion({
    this.id = const Value.absent(),
    this.folderId = const Value.absent(),
    this.filePath = const Value.absent(),
    this.relativePath = const Value.absent(),
    this.fileSize = const Value.absent(),
    this.modifiedAtMs = const Value.absent(),
    this.title = const Value.absent(),
    this.artist = const Value.absent(),
    this.albumArtist = const Value.absent(),
    this.album = const Value.absent(),
    this.artistId = const Value.absent(),
    this.albumId = const Value.absent(),
    this.genre = const Value.absent(),
    this.year = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.bitRate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.bitDepth = const Value.absent(),
    this.channels = const Value.absent(),
    this.suffix = const Value.absent(),
    this.contentType = const Value.absent(),
    this.rgTrackGain = const Value.absent(),
    this.rgAlbumGain = const Value.absent(),
    this.rgTrackPeak = const Value.absent(),
    this.rgAlbumPeak = const Value.absent(),
    this.coverId = const Value.absent(),
    this.coverPath = const Value.absent(),
    this.embeddedLyrics = const Value.absent(),
    this.starred = const Value.absent(),
    this.starredAt = const Value.absent(),
    this.userRating = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTracksCompanion.insert({
    required String id,
    required String folderId,
    required String filePath,
    this.relativePath = const Value.absent(),
    this.fileSize = const Value.absent(),
    this.modifiedAtMs = const Value.absent(),
    required String title,
    this.artist = const Value.absent(),
    this.albumArtist = const Value.absent(),
    this.album = const Value.absent(),
    this.artistId = const Value.absent(),
    this.albumId = const Value.absent(),
    this.genre = const Value.absent(),
    this.year = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.durationSec = const Value.absent(),
    this.bitRate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.bitDepth = const Value.absent(),
    this.channels = const Value.absent(),
    this.suffix = const Value.absent(),
    this.contentType = const Value.absent(),
    this.rgTrackGain = const Value.absent(),
    this.rgAlbumGain = const Value.absent(),
    this.rgTrackPeak = const Value.absent(),
    this.rgAlbumPeak = const Value.absent(),
    this.coverId = const Value.absent(),
    this.coverPath = const Value.absent(),
    this.embeddedLyrics = const Value.absent(),
    this.starred = const Value.absent(),
    this.starredAt = const Value.absent(),
    this.userRating = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       folderId = Value(folderId),
       filePath = Value(filePath),
       title = Value(title);
  static Insertable<LocalTrack> custom({
    Expression<String>? id,
    Expression<String>? folderId,
    Expression<String>? filePath,
    Expression<String>? relativePath,
    Expression<int>? fileSize,
    Expression<int>? modifiedAtMs,
    Expression<String>? title,
    Expression<String>? artist,
    Expression<String>? albumArtist,
    Expression<String>? album,
    Expression<String>? artistId,
    Expression<String>? albumId,
    Expression<String>? genre,
    Expression<int>? year,
    Expression<int>? trackNumber,
    Expression<int>? discNumber,
    Expression<int>? durationSec,
    Expression<int>? bitRate,
    Expression<int>? sampleRate,
    Expression<int>? bitDepth,
    Expression<int>? channels,
    Expression<String>? suffix,
    Expression<String>? contentType,
    Expression<double>? rgTrackGain,
    Expression<double>? rgAlbumGain,
    Expression<double>? rgTrackPeak,
    Expression<double>? rgAlbumPeak,
    Expression<String>? coverId,
    Expression<String>? coverPath,
    Expression<String>? embeddedLyrics,
    Expression<bool>? starred,
    Expression<DateTime>? starredAt,
    Expression<int>? userRating,
    Expression<int>? playCount,
    Expression<DateTime>? lastPlayedAt,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (folderId != null) 'folder_id': folderId,
      if (filePath != null) 'file_path': filePath,
      if (relativePath != null) 'relative_path': relativePath,
      if (fileSize != null) 'file_size': fileSize,
      if (modifiedAtMs != null) 'modified_at_ms': modifiedAtMs,
      if (title != null) 'title': title,
      if (artist != null) 'artist': artist,
      if (albumArtist != null) 'album_artist': albumArtist,
      if (album != null) 'album': album,
      if (artistId != null) 'artist_id': artistId,
      if (albumId != null) 'album_id': albumId,
      if (genre != null) 'genre': genre,
      if (year != null) 'year': year,
      if (trackNumber != null) 'track_number': trackNumber,
      if (discNumber != null) 'disc_number': discNumber,
      if (durationSec != null) 'duration_sec': durationSec,
      if (bitRate != null) 'bit_rate': bitRate,
      if (sampleRate != null) 'sample_rate': sampleRate,
      if (bitDepth != null) 'bit_depth': bitDepth,
      if (channels != null) 'channels': channels,
      if (suffix != null) 'suffix': suffix,
      if (contentType != null) 'content_type': contentType,
      if (rgTrackGain != null) 'rg_track_gain': rgTrackGain,
      if (rgAlbumGain != null) 'rg_album_gain': rgAlbumGain,
      if (rgTrackPeak != null) 'rg_track_peak': rgTrackPeak,
      if (rgAlbumPeak != null) 'rg_album_peak': rgAlbumPeak,
      if (coverId != null) 'cover_id': coverId,
      if (coverPath != null) 'cover_path': coverPath,
      if (embeddedLyrics != null) 'embedded_lyrics': embeddedLyrics,
      if (starred != null) 'starred': starred,
      if (starredAt != null) 'starred_at': starredAt,
      if (userRating != null) 'user_rating': userRating,
      if (playCount != null) 'play_count': playCount,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTracksCompanion copyWith({
    Value<String>? id,
    Value<String>? folderId,
    Value<String>? filePath,
    Value<String>? relativePath,
    Value<int>? fileSize,
    Value<int>? modifiedAtMs,
    Value<String>? title,
    Value<String>? artist,
    Value<String>? albumArtist,
    Value<String>? album,
    Value<String>? artistId,
    Value<String>? albumId,
    Value<String>? genre,
    Value<int>? year,
    Value<int>? trackNumber,
    Value<int>? discNumber,
    Value<int>? durationSec,
    Value<int>? bitRate,
    Value<int?>? sampleRate,
    Value<int?>? bitDepth,
    Value<int?>? channels,
    Value<String>? suffix,
    Value<String>? contentType,
    Value<double?>? rgTrackGain,
    Value<double?>? rgAlbumGain,
    Value<double?>? rgTrackPeak,
    Value<double?>? rgAlbumPeak,
    Value<String>? coverId,
    Value<String?>? coverPath,
    Value<String?>? embeddedLyrics,
    Value<bool>? starred,
    Value<DateTime?>? starredAt,
    Value<int>? userRating,
    Value<int>? playCount,
    Value<DateTime?>? lastPlayedAt,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return LocalTracksCompanion(
      id: id ?? this.id,
      folderId: folderId ?? this.folderId,
      filePath: filePath ?? this.filePath,
      relativePath: relativePath ?? this.relativePath,
      fileSize: fileSize ?? this.fileSize,
      modifiedAtMs: modifiedAtMs ?? this.modifiedAtMs,
      title: title ?? this.title,
      artist: artist ?? this.artist,
      albumArtist: albumArtist ?? this.albumArtist,
      album: album ?? this.album,
      artistId: artistId ?? this.artistId,
      albumId: albumId ?? this.albumId,
      genre: genre ?? this.genre,
      year: year ?? this.year,
      trackNumber: trackNumber ?? this.trackNumber,
      discNumber: discNumber ?? this.discNumber,
      durationSec: durationSec ?? this.durationSec,
      bitRate: bitRate ?? this.bitRate,
      sampleRate: sampleRate ?? this.sampleRate,
      bitDepth: bitDepth ?? this.bitDepth,
      channels: channels ?? this.channels,
      suffix: suffix ?? this.suffix,
      contentType: contentType ?? this.contentType,
      rgTrackGain: rgTrackGain ?? this.rgTrackGain,
      rgAlbumGain: rgAlbumGain ?? this.rgAlbumGain,
      rgTrackPeak: rgTrackPeak ?? this.rgTrackPeak,
      rgAlbumPeak: rgAlbumPeak ?? this.rgAlbumPeak,
      coverId: coverId ?? this.coverId,
      coverPath: coverPath ?? this.coverPath,
      embeddedLyrics: embeddedLyrics ?? this.embeddedLyrics,
      starred: starred ?? this.starred,
      starredAt: starredAt ?? this.starredAt,
      userRating: userRating ?? this.userRating,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (folderId.present) {
      map['folder_id'] = Variable<String>(folderId.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (relativePath.present) {
      map['relative_path'] = Variable<String>(relativePath.value);
    }
    if (fileSize.present) {
      map['file_size'] = Variable<int>(fileSize.value);
    }
    if (modifiedAtMs.present) {
      map['modified_at_ms'] = Variable<int>(modifiedAtMs.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (artist.present) {
      map['artist'] = Variable<String>(artist.value);
    }
    if (albumArtist.present) {
      map['album_artist'] = Variable<String>(albumArtist.value);
    }
    if (album.present) {
      map['album'] = Variable<String>(album.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (genre.present) {
      map['genre'] = Variable<String>(genre.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (trackNumber.present) {
      map['track_number'] = Variable<int>(trackNumber.value);
    }
    if (discNumber.present) {
      map['disc_number'] = Variable<int>(discNumber.value);
    }
    if (durationSec.present) {
      map['duration_sec'] = Variable<int>(durationSec.value);
    }
    if (bitRate.present) {
      map['bit_rate'] = Variable<int>(bitRate.value);
    }
    if (sampleRate.present) {
      map['sample_rate'] = Variable<int>(sampleRate.value);
    }
    if (bitDepth.present) {
      map['bit_depth'] = Variable<int>(bitDepth.value);
    }
    if (channels.present) {
      map['channels'] = Variable<int>(channels.value);
    }
    if (suffix.present) {
      map['suffix'] = Variable<String>(suffix.value);
    }
    if (contentType.present) {
      map['content_type'] = Variable<String>(contentType.value);
    }
    if (rgTrackGain.present) {
      map['rg_track_gain'] = Variable<double>(rgTrackGain.value);
    }
    if (rgAlbumGain.present) {
      map['rg_album_gain'] = Variable<double>(rgAlbumGain.value);
    }
    if (rgTrackPeak.present) {
      map['rg_track_peak'] = Variable<double>(rgTrackPeak.value);
    }
    if (rgAlbumPeak.present) {
      map['rg_album_peak'] = Variable<double>(rgAlbumPeak.value);
    }
    if (coverId.present) {
      map['cover_id'] = Variable<String>(coverId.value);
    }
    if (coverPath.present) {
      map['cover_path'] = Variable<String>(coverPath.value);
    }
    if (embeddedLyrics.present) {
      map['embedded_lyrics'] = Variable<String>(embeddedLyrics.value);
    }
    if (starred.present) {
      map['starred'] = Variable<bool>(starred.value);
    }
    if (starredAt.present) {
      map['starred_at'] = Variable<DateTime>(starredAt.value);
    }
    if (userRating.present) {
      map['user_rating'] = Variable<int>(userRating.value);
    }
    if (playCount.present) {
      map['play_count'] = Variable<int>(playCount.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalTracksCompanion(')
          ..write('id: $id, ')
          ..write('folderId: $folderId, ')
          ..write('filePath: $filePath, ')
          ..write('relativePath: $relativePath, ')
          ..write('fileSize: $fileSize, ')
          ..write('modifiedAtMs: $modifiedAtMs, ')
          ..write('title: $title, ')
          ..write('artist: $artist, ')
          ..write('albumArtist: $albumArtist, ')
          ..write('album: $album, ')
          ..write('artistId: $artistId, ')
          ..write('albumId: $albumId, ')
          ..write('genre: $genre, ')
          ..write('year: $year, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('durationSec: $durationSec, ')
          ..write('bitRate: $bitRate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('bitDepth: $bitDepth, ')
          ..write('channels: $channels, ')
          ..write('suffix: $suffix, ')
          ..write('contentType: $contentType, ')
          ..write('rgTrackGain: $rgTrackGain, ')
          ..write('rgAlbumGain: $rgAlbumGain, ')
          ..write('rgTrackPeak: $rgTrackPeak, ')
          ..write('rgAlbumPeak: $rgAlbumPeak, ')
          ..write('coverId: $coverId, ')
          ..write('coverPath: $coverPath, ')
          ..write('embeddedLyrics: $embeddedLyrics, ')
          ..write('starred: $starred, ')
          ..write('starredAt: $starredAt, ')
          ..write('userRating: $userRating, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPlaylistsTable extends LocalPlaylists
    with TableInfo<$LocalPlaylistsTable, LocalPlaylist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _commentMeta = const VerificationMeta(
    'comment',
  );
  @override
  late final GeneratedColumn<String> comment = GeneratedColumn<String>(
    'comment',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _updatedAtMeta = const VerificationMeta(
    'updatedAt',
  );
  @override
  late final GeneratedColumn<DateTime> updatedAt = GeneratedColumn<DateTime>(
    'updated_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    name,
    comment,
    createdAt,
    updatedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPlaylist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('comment')) {
      context.handle(
        _commentMeta,
        comment.isAcceptableOrUnknown(data['comment']!, _commentMeta),
      );
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('updated_at')) {
      context.handle(
        _updatedAtMeta,
        updatedAt.isAcceptableOrUnknown(data['updated_at']!, _updatedAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalPlaylist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPlaylist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      comment: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}comment'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      updatedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}updated_at'],
      )!,
    );
  }

  @override
  $LocalPlaylistsTable createAlias(String alias) {
    return $LocalPlaylistsTable(attachedDatabase, alias);
  }
}

class LocalPlaylist extends DataClass implements Insertable<LocalPlaylist> {
  final String id;
  final String name;
  final String comment;
  final DateTime createdAt;
  final DateTime updatedAt;
  const LocalPlaylist({
    required this.id,
    required this.name,
    required this.comment,
    required this.createdAt,
    required this.updatedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['comment'] = Variable<String>(comment);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['updated_at'] = Variable<DateTime>(updatedAt);
    return map;
  }

  LocalPlaylistsCompanion toCompanion(bool nullToAbsent) {
    return LocalPlaylistsCompanion(
      id: Value(id),
      name: Value(name),
      comment: Value(comment),
      createdAt: Value(createdAt),
      updatedAt: Value(updatedAt),
    );
  }

  factory LocalPlaylist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPlaylist(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      comment: serializer.fromJson<String>(json['comment']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      updatedAt: serializer.fromJson<DateTime>(json['updatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'comment': serializer.toJson<String>(comment),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'updatedAt': serializer.toJson<DateTime>(updatedAt),
    };
  }

  LocalPlaylist copyWith({
    String? id,
    String? name,
    String? comment,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) => LocalPlaylist(
    id: id ?? this.id,
    name: name ?? this.name,
    comment: comment ?? this.comment,
    createdAt: createdAt ?? this.createdAt,
    updatedAt: updatedAt ?? this.updatedAt,
  );
  LocalPlaylist copyWithCompanion(LocalPlaylistsCompanion data) {
    return LocalPlaylist(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      comment: data.comment.present ? data.comment.value : this.comment,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      updatedAt: data.updatedAt.present ? data.updatedAt.value : this.updatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylist(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('comment: $comment, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, name, comment, createdAt, updatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPlaylist &&
          other.id == this.id &&
          other.name == this.name &&
          other.comment == this.comment &&
          other.createdAt == this.createdAt &&
          other.updatedAt == this.updatedAt);
}

class LocalPlaylistsCompanion extends UpdateCompanion<LocalPlaylist> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> comment;
  final Value<DateTime> createdAt;
  final Value<DateTime> updatedAt;
  final Value<int> rowid;
  const LocalPlaylistsCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.comment = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPlaylistsCompanion.insert({
    required String id,
    required String name,
    this.comment = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.updatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       name = Value(name);
  static Insertable<LocalPlaylist> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? comment,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? updatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (comment != null) 'comment': comment,
      if (createdAt != null) 'created_at': createdAt,
      if (updatedAt != null) 'updated_at': updatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPlaylistsCompanion copyWith({
    Value<String>? id,
    Value<String>? name,
    Value<String>? comment,
    Value<DateTime>? createdAt,
    Value<DateTime>? updatedAt,
    Value<int>? rowid,
  }) {
    return LocalPlaylistsCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      comment: comment ?? this.comment,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (comment.present) {
      map['comment'] = Variable<String>(comment.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (updatedAt.present) {
      map['updated_at'] = Variable<DateTime>(updatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('comment: $comment, ')
          ..write('createdAt: $createdAt, ')
          ..write('updatedAt: $updatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPlaylistEntriesTable extends LocalPlaylistEntries
    with TableInfo<$LocalPlaylistEntriesTable, LocalPlaylistEntry> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPlaylistEntriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [playlistId, position, trackId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_playlist_entries';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPlaylistEntry> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {playlistId, position};
  @override
  LocalPlaylistEntry map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPlaylistEntry(
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
    );
  }

  @override
  $LocalPlaylistEntriesTable createAlias(String alias) {
    return $LocalPlaylistEntriesTable(attachedDatabase, alias);
  }
}

class LocalPlaylistEntry extends DataClass
    implements Insertable<LocalPlaylistEntry> {
  final String playlistId;
  final int position;
  final String trackId;
  const LocalPlaylistEntry({
    required this.playlistId,
    required this.position,
    required this.trackId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['playlist_id'] = Variable<String>(playlistId);
    map['position'] = Variable<int>(position);
    map['track_id'] = Variable<String>(trackId);
    return map;
  }

  LocalPlaylistEntriesCompanion toCompanion(bool nullToAbsent) {
    return LocalPlaylistEntriesCompanion(
      playlistId: Value(playlistId),
      position: Value(position),
      trackId: Value(trackId),
    );
  }

  factory LocalPlaylistEntry.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPlaylistEntry(
      playlistId: serializer.fromJson<String>(json['playlistId']),
      position: serializer.fromJson<int>(json['position']),
      trackId: serializer.fromJson<String>(json['trackId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'playlistId': serializer.toJson<String>(playlistId),
      'position': serializer.toJson<int>(position),
      'trackId': serializer.toJson<String>(trackId),
    };
  }

  LocalPlaylistEntry copyWith({
    String? playlistId,
    int? position,
    String? trackId,
  }) => LocalPlaylistEntry(
    playlistId: playlistId ?? this.playlistId,
    position: position ?? this.position,
    trackId: trackId ?? this.trackId,
  );
  LocalPlaylistEntry copyWithCompanion(LocalPlaylistEntriesCompanion data) {
    return LocalPlaylistEntry(
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      position: data.position.present ? data.position.value : this.position,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylistEntry(')
          ..write('playlistId: $playlistId, ')
          ..write('position: $position, ')
          ..write('trackId: $trackId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(playlistId, position, trackId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPlaylistEntry &&
          other.playlistId == this.playlistId &&
          other.position == this.position &&
          other.trackId == this.trackId);
}

class LocalPlaylistEntriesCompanion
    extends UpdateCompanion<LocalPlaylistEntry> {
  final Value<String> playlistId;
  final Value<int> position;
  final Value<String> trackId;
  final Value<int> rowid;
  const LocalPlaylistEntriesCompanion({
    this.playlistId = const Value.absent(),
    this.position = const Value.absent(),
    this.trackId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPlaylistEntriesCompanion.insert({
    required String playlistId,
    required int position,
    required String trackId,
    this.rowid = const Value.absent(),
  }) : playlistId = Value(playlistId),
       position = Value(position),
       trackId = Value(trackId);
  static Insertable<LocalPlaylistEntry> custom({
    Expression<String>? playlistId,
    Expression<int>? position,
    Expression<String>? trackId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (playlistId != null) 'playlist_id': playlistId,
      if (position != null) 'position': position,
      if (trackId != null) 'track_id': trackId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPlaylistEntriesCompanion copyWith({
    Value<String>? playlistId,
    Value<int>? position,
    Value<String>? trackId,
    Value<int>? rowid,
  }) {
    return LocalPlaylistEntriesCompanion(
      playlistId: playlistId ?? this.playlistId,
      position: position ?? this.position,
      trackId: trackId ?? this.trackId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylistEntriesCompanion(')
          ..write('playlistId: $playlistId, ')
          ..write('position: $position, ')
          ..write('trackId: $trackId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPlayEventsTable extends LocalPlayEvents
    with TableInfo<$LocalPlayEventsTable, LocalPlayEvent> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPlayEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playedAtMsMeta = const VerificationMeta(
    'playedAtMs',
  );
  @override
  late final GeneratedColumn<int> playedAtMs = GeneratedColumn<int>(
    'played_at_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, trackId, playedAtMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_play_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPlayEvent> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('played_at_ms')) {
      context.handle(
        _playedAtMsMeta,
        playedAtMs.isAcceptableOrUnknown(
          data['played_at_ms']!,
          _playedAtMsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_playedAtMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  LocalPlayEvent map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPlayEvent(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      playedAtMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}played_at_ms'],
      )!,
    );
  }

  @override
  $LocalPlayEventsTable createAlias(String alias) {
    return $LocalPlayEventsTable(attachedDatabase, alias);
  }
}

class LocalPlayEvent extends DataClass implements Insertable<LocalPlayEvent> {
  final int id;
  final String trackId;
  final int playedAtMs;
  const LocalPlayEvent({
    required this.id,
    required this.trackId,
    required this.playedAtMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['track_id'] = Variable<String>(trackId);
    map['played_at_ms'] = Variable<int>(playedAtMs);
    return map;
  }

  LocalPlayEventsCompanion toCompanion(bool nullToAbsent) {
    return LocalPlayEventsCompanion(
      id: Value(id),
      trackId: Value(trackId),
      playedAtMs: Value(playedAtMs),
    );
  }

  factory LocalPlayEvent.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPlayEvent(
      id: serializer.fromJson<int>(json['id']),
      trackId: serializer.fromJson<String>(json['trackId']),
      playedAtMs: serializer.fromJson<int>(json['playedAtMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'trackId': serializer.toJson<String>(trackId),
      'playedAtMs': serializer.toJson<int>(playedAtMs),
    };
  }

  LocalPlayEvent copyWith({int? id, String? trackId, int? playedAtMs}) =>
      LocalPlayEvent(
        id: id ?? this.id,
        trackId: trackId ?? this.trackId,
        playedAtMs: playedAtMs ?? this.playedAtMs,
      );
  LocalPlayEvent copyWithCompanion(LocalPlayEventsCompanion data) {
    return LocalPlayEvent(
      id: data.id.present ? data.id.value : this.id,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      playedAtMs: data.playedAtMs.present
          ? data.playedAtMs.value
          : this.playedAtMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlayEvent(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('playedAtMs: $playedAtMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, trackId, playedAtMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPlayEvent &&
          other.id == this.id &&
          other.trackId == this.trackId &&
          other.playedAtMs == this.playedAtMs);
}

class LocalPlayEventsCompanion extends UpdateCompanion<LocalPlayEvent> {
  final Value<int> id;
  final Value<String> trackId;
  final Value<int> playedAtMs;
  const LocalPlayEventsCompanion({
    this.id = const Value.absent(),
    this.trackId = const Value.absent(),
    this.playedAtMs = const Value.absent(),
  });
  LocalPlayEventsCompanion.insert({
    this.id = const Value.absent(),
    required String trackId,
    required int playedAtMs,
  }) : trackId = Value(trackId),
       playedAtMs = Value(playedAtMs);
  static Insertable<LocalPlayEvent> custom({
    Expression<int>? id,
    Expression<String>? trackId,
    Expression<int>? playedAtMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (trackId != null) 'track_id': trackId,
      if (playedAtMs != null) 'played_at_ms': playedAtMs,
    });
  }

  LocalPlayEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? trackId,
    Value<int>? playedAtMs,
  }) {
    return LocalPlayEventsCompanion(
      id: id ?? this.id,
      trackId: trackId ?? this.trackId,
      playedAtMs: playedAtMs ?? this.playedAtMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (playedAtMs.present) {
      map['played_at_ms'] = Variable<int>(playedAtMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlayEventsCompanion(')
          ..write('id: $id, ')
          ..write('trackId: $trackId, ')
          ..write('playedAtMs: $playedAtMs')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $ServersTable servers = $ServersTable(this);
  late final $KvSettingsTable kvSettings = $KvSettingsTable(this);
  late final $AppLogsTable appLogs = $AppLogsTable(this);
  late final $DownloadedTracksTable downloadedTracks = $DownloadedTracksTable(
    this,
  );
  late final $DownloadContainersTable downloadContainers =
      $DownloadContainersTable(this);
  late final $UiCacheEntriesTable uiCacheEntries = $UiCacheEntriesTable(this);
  late final $PendingScrobblesTable pendingScrobbles = $PendingScrobblesTable(
    this,
  );
  late final $LocalFoldersTable localFolders = $LocalFoldersTable(this);
  late final $LocalTracksTable localTracks = $LocalTracksTable(this);
  late final $LocalPlaylistsTable localPlaylists = $LocalPlaylistsTable(this);
  late final $LocalPlaylistEntriesTable localPlaylistEntries =
      $LocalPlaylistEntriesTable(this);
  late final $LocalPlayEventsTable localPlayEvents = $LocalPlayEventsTable(
    this,
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    servers,
    kvSettings,
    appLogs,
    downloadedTracks,
    downloadContainers,
    uiCacheEntries,
    pendingScrobbles,
    localFolders,
    localTracks,
    localPlaylists,
    localPlaylistEntries,
    localPlayEvents,
  ];
}

typedef $$ServersTableCreateCompanionBuilder = ServersCompanion Function({
  required String id,
  required String name,
  required String baseUrl,
  required String authMode,
  Value<String> username,
  required String credential,
  Value<bool> isActive,
  Value<bool> isAdmin,
  Value<String> serverType,
  Value<String> serverVersion,
  Value<String> onzokuVersion,
  Value<String> extensionsJson,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});
typedef $$ServersTableUpdateCompanionBuilder = ServersCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> baseUrl,
  Value<String> authMode,
  Value<String> username,
  Value<String> credential,
  Value<bool> isActive,
  Value<bool> isAdmin,
  Value<String> serverType,
  Value<String> serverVersion,
  Value<String> onzokuVersion,
  Value<String> extensionsJson,
  Value<DateTime> updatedAt,
  Value<int> rowid,
});

class $$ServersTableFilterComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get baseUrl => $composableBuilder(
    column: $table.baseUrl,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get authMode => $composableBuilder(
    column: $table.authMode,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get credential => $composableBuilder(
    column: $table.credential,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get isAdmin => $composableBuilder(
    column: $table.isAdmin,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverType => $composableBuilder(
    column: $table.serverType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get onzokuVersion => $composableBuilder(
    column: $table.onzokuVersion,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get extensionsJson => $composableBuilder(
    column: $table.extensionsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ServersTableOrderingComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get baseUrl => $composableBuilder(
    column: $table.baseUrl,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get authMode => $composableBuilder(
    column: $table.authMode,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get username => $composableBuilder(
    column: $table.username,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get credential => $composableBuilder(
    column: $table.credential,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isActive => $composableBuilder(
    column: $table.isActive,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get isAdmin => $composableBuilder(
    column: $table.isAdmin,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverType => $composableBuilder(
    column: $table.serverType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get onzokuVersion => $composableBuilder(
    column: $table.onzokuVersion,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get extensionsJson => $composableBuilder(
    column: $table.extensionsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ServersTableAnnotationComposer
    extends Composer<_$AppDatabase, $ServersTable> {
  $$ServersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get baseUrl =>
      $composableBuilder(column: $table.baseUrl, builder: (column) => column);

  GeneratedColumn<String> get authMode =>
      $composableBuilder(column: $table.authMode, builder: (column) => column);

  GeneratedColumn<String> get username =>
      $composableBuilder(column: $table.username, builder: (column) => column);

  GeneratedColumn<String> get credential => $composableBuilder(
    column: $table.credential,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<bool> get isAdmin =>
      $composableBuilder(column: $table.isAdmin, builder: (column) => column);

  GeneratedColumn<String> get serverType => $composableBuilder(
    column: $table.serverType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get serverVersion => $composableBuilder(
    column: $table.serverVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get onzokuVersion => $composableBuilder(
    column: $table.onzokuVersion,
    builder: (column) => column,
  );

  GeneratedColumn<String> get extensionsJson => $composableBuilder(
    column: $table.extensionsJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$ServersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ServersTable,
          Server,
          $$ServersTableFilterComposer,
          $$ServersTableOrderingComposer,
          $$ServersTableAnnotationComposer,
          $$ServersTableCreateCompanionBuilder,
          $$ServersTableUpdateCompanionBuilder,
          (Server, BaseReferences<_$AppDatabase, $ServersTable, Server>),
          Server,
          PrefetchHooks Function()
        > {
  $$ServersTableTableManager(_$AppDatabase db, $ServersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ServersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ServersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ServersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> baseUrl = const Value.absent(),
                Value<String> authMode = const Value.absent(),
                Value<String> username = const Value.absent(),
                Value<String> credential = const Value.absent(),
                Value<bool> isActive = const Value.absent(),
                Value<bool> isAdmin = const Value.absent(),
                Value<String> serverType = const Value.absent(),
                Value<String> serverVersion = const Value.absent(),
                Value<String> onzokuVersion = const Value.absent(),
                Value<String> extensionsJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ServersCompanion(
                id: id,
                name: name,
                baseUrl: baseUrl,
                authMode: authMode,
                username: username,
                credential: credential,
                isActive: isActive,
                isAdmin: isAdmin,
                serverType: serverType,
                serverVersion: serverVersion,
                onzokuVersion: onzokuVersion,
                extensionsJson: extensionsJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String baseUrl,
                required String authMode,
                Value<String> username = const Value.absent(),
                required String credential,
                Value<bool> isActive = const Value.absent(),
                Value<bool> isAdmin = const Value.absent(),
                Value<String> serverType = const Value.absent(),
                Value<String> serverVersion = const Value.absent(),
                Value<String> onzokuVersion = const Value.absent(),
                Value<String> extensionsJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ServersCompanion.insert(
                id: id,
                name: name,
                baseUrl: baseUrl,
                authMode: authMode,
                username: username,
                credential: credential,
                isActive: isActive,
                isAdmin: isAdmin,
                serverType: serverType,
                serverVersion: serverVersion,
                onzokuVersion: onzokuVersion,
                extensionsJson: extensionsJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ServersTable, Server>(table),
                  BaseReferences<_$AppDatabase, $ServersTable, Server>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ServersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ServersTable,
      Server,
      $$ServersTableFilterComposer,
      $$ServersTableOrderingComposer,
      $$ServersTableAnnotationComposer,
      $$ServersTableCreateCompanionBuilder,
      $$ServersTableUpdateCompanionBuilder,
      (Server, BaseReferences<_$AppDatabase, $ServersTable, Server>),
      Server,
      PrefetchHooks Function()
    >;
typedef $$KvSettingsTableCreateCompanionBuilder = KvSettingsCompanion Function({
  required String key,
  required String value,
  Value<int> rowid,
});
typedef $$KvSettingsTableUpdateCompanionBuilder = KvSettingsCompanion Function({
  Value<String> key,
  Value<String> value,
  Value<int> rowid,
});

class $$KvSettingsTableFilterComposer
    extends Composer<_$AppDatabase, $KvSettingsTable> {
  $$KvSettingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnFilters(column),
  );
}

class $$KvSettingsTableOrderingComposer
    extends Composer<_$AppDatabase, $KvSettingsTable> {
  $$KvSettingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get key => $composableBuilder(
    column: $table.key,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get value => $composableBuilder(
    column: $table.value,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$KvSettingsTableAnnotationComposer
    extends Composer<_$AppDatabase, $KvSettingsTable> {
  $$KvSettingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get key =>
      $composableBuilder(column: $table.key, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);
}

class $$KvSettingsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $KvSettingsTable,
          KvSetting,
          $$KvSettingsTableFilterComposer,
          $$KvSettingsTableOrderingComposer,
          $$KvSettingsTableAnnotationComposer,
          $$KvSettingsTableCreateCompanionBuilder,
          $$KvSettingsTableUpdateCompanionBuilder,
          (
            KvSetting,
            BaseReferences<_$AppDatabase, $KvSettingsTable, KvSetting>,
          ),
          KvSetting,
          PrefetchHooks Function()
        > {
  $$KvSettingsTableTableManager(_$AppDatabase db, $KvSettingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$KvSettingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$KvSettingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$KvSettingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> key = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) => KvSettingsCompanion(key: key, value: value, rowid: rowid),
          createCompanionCallback:
              ({
                required String key,
                required String value,
                Value<int> rowid = const Value.absent(),
              }) => KvSettingsCompanion.insert(
                key: key,
                value: value,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$KvSettingsTable, KvSetting>(table),
                  BaseReferences<_$AppDatabase, $KvSettingsTable, KvSetting>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$KvSettingsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $KvSettingsTable,
      KvSetting,
      $$KvSettingsTableFilterComposer,
      $$KvSettingsTableOrderingComposer,
      $$KvSettingsTableAnnotationComposer,
      $$KvSettingsTableCreateCompanionBuilder,
      $$KvSettingsTableUpdateCompanionBuilder,
      (KvSetting, BaseReferences<_$AppDatabase, $KvSettingsTable, KvSetting>),
      KvSetting,
      PrefetchHooks Function()
    >;
typedef $$AppLogsTableCreateCompanionBuilder = AppLogsCompanion Function({
  Value<int> id,
  Value<DateTime> createdAt,
  required String level,
  required String message,
});
typedef $$AppLogsTableUpdateCompanionBuilder = AppLogsCompanion Function({
  Value<int> id,
  Value<DateTime> createdAt,
  Value<String> level,
  Value<String> message,
});

class $$AppLogsTableFilterComposer
    extends Composer<_$AppDatabase, $AppLogsTable> {
  $$AppLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AppLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $AppLogsTable> {
  $$AppLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get level => $composableBuilder(
    column: $table.level,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get message => $composableBuilder(
    column: $table.message,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AppLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $AppLogsTable> {
  $$AppLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<String> get message =>
      $composableBuilder(column: $table.message, builder: (column) => column);
}

class $$AppLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $AppLogsTable,
          AppLog,
          $$AppLogsTableFilterComposer,
          $$AppLogsTableOrderingComposer,
          $$AppLogsTableAnnotationComposer,
          $$AppLogsTableCreateCompanionBuilder,
          $$AppLogsTableUpdateCompanionBuilder,
          (AppLog, BaseReferences<_$AppDatabase, $AppLogsTable, AppLog>),
          AppLog,
          PrefetchHooks Function()
        > {
  $$AppLogsTableTableManager(_$AppDatabase db, $AppLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AppLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AppLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AppLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> level = const Value.absent(),
                Value<String> message = const Value.absent(),
              }) => AppLogsCompanion(
                id: id,
                createdAt: createdAt,
                level: level,
                message: message,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                required String level,
                required String message,
              }) => AppLogsCompanion.insert(
                id: id,
                createdAt: createdAt,
                level: level,
                message: message,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AppLogsTable, AppLog>(table),
                  BaseReferences<_$AppDatabase, $AppLogsTable, AppLog>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AppLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $AppLogsTable,
      AppLog,
      $$AppLogsTableFilterComposer,
      $$AppLogsTableOrderingComposer,
      $$AppLogsTableAnnotationComposer,
      $$AppLogsTableCreateCompanionBuilder,
      $$AppLogsTableUpdateCompanionBuilder,
      (AppLog, BaseReferences<_$AppDatabase, $AppLogsTable, AppLog>),
      AppLog,
      PrefetchHooks Function()
    >;
typedef $$DownloadedTracksTableCreateCompanionBuilder =
    DownloadedTracksCompanion Function({
      required String serverId,
      required String trackId,
      required String title,
      Value<String> artist,
      Value<String> album,
      Value<String> coverId,
      required String trackJson,
      Value<String> localPath,
      Value<String?> coverPath,
      Value<String?> lyricsJson,
      Value<String> qualityPreset,
      Value<String> format,
      Value<int> bitRate,
      Value<int> fileBytes,
      Value<String> status,
      Value<int> bytesReceived,
      Value<int> totalBytes,
      Value<String?> errorMessage,
      Value<DateTime> addedAt,
      Value<DateTime> lastPlayedAt,
      Value<DateTime?> completedAt,
      Value<int> rowid,
    });
typedef $$DownloadedTracksTableUpdateCompanionBuilder =
    DownloadedTracksCompanion Function({
      Value<String> serverId,
      Value<String> trackId,
      Value<String> title,
      Value<String> artist,
      Value<String> album,
      Value<String> coverId,
      Value<String> trackJson,
      Value<String> localPath,
      Value<String?> coverPath,
      Value<String?> lyricsJson,
      Value<String> qualityPreset,
      Value<String> format,
      Value<int> bitRate,
      Value<int> fileBytes,
      Value<String> status,
      Value<int> bytesReceived,
      Value<int> totalBytes,
      Value<String?> errorMessage,
      Value<DateTime> addedAt,
      Value<DateTime> lastPlayedAt,
      Value<DateTime?> completedAt,
      Value<int> rowid,
    });

class $$DownloadedTracksTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadedTracksTable> {
  $$DownloadedTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverPath => $composableBuilder(
    column: $table.coverPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get lyricsJson => $composableBuilder(
    column: $table.lyricsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get qualityPreset => $composableBuilder(
    column: $table.qualityPreset,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitRate => $composableBuilder(
    column: $table.bitRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileBytes => $composableBuilder(
    column: $table.fileBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bytesReceived => $composableBuilder(
    column: $table.bytesReceived,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadedTracksTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadedTracksTable> {
  $$DownloadedTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get localPath => $composableBuilder(
    column: $table.localPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverPath => $composableBuilder(
    column: $table.coverPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get lyricsJson => $composableBuilder(
    column: $table.lyricsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get qualityPreset => $composableBuilder(
    column: $table.qualityPreset,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitRate => $composableBuilder(
    column: $table.bitRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileBytes => $composableBuilder(
    column: $table.fileBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bytesReceived => $composableBuilder(
    column: $table.bytesReceived,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadedTracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadedTracksTable> {
  $$DownloadedTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get album =>
      $composableBuilder(column: $table.album, builder: (column) => column);

  GeneratedColumn<String> get coverId =>
      $composableBuilder(column: $table.coverId, builder: (column) => column);

  GeneratedColumn<String> get trackJson =>
      $composableBuilder(column: $table.trackJson, builder: (column) => column);

  GeneratedColumn<String> get localPath =>
      $composableBuilder(column: $table.localPath, builder: (column) => column);

  GeneratedColumn<String> get coverPath =>
      $composableBuilder(column: $table.coverPath, builder: (column) => column);

  GeneratedColumn<String> get lyricsJson => $composableBuilder(
    column: $table.lyricsJson,
    builder: (column) => column,
  );

  GeneratedColumn<String> get qualityPreset => $composableBuilder(
    column: $table.qualityPreset,
    builder: (column) => column,
  );

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<int> get bitRate =>
      $composableBuilder(column: $table.bitRate, builder: (column) => column);

  GeneratedColumn<int> get fileBytes =>
      $composableBuilder(column: $table.fileBytes, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get bytesReceived => $composableBuilder(
    column: $table.bytesReceived,
    builder: (column) => column,
  );

  GeneratedColumn<int> get totalBytes => $composableBuilder(
    column: $table.totalBytes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get errorMessage => $composableBuilder(
    column: $table.errorMessage,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get completedAt => $composableBuilder(
    column: $table.completedAt,
    builder: (column) => column,
  );
}

class $$DownloadedTracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadedTracksTable,
          DownloadedTrack,
          $$DownloadedTracksTableFilterComposer,
          $$DownloadedTracksTableOrderingComposer,
          $$DownloadedTracksTableAnnotationComposer,
          $$DownloadedTracksTableCreateCompanionBuilder,
          $$DownloadedTracksTableUpdateCompanionBuilder,
          (
            DownloadedTrack,
            BaseReferences<
              _$AppDatabase,
              $DownloadedTracksTable,
              DownloadedTrack
            >,
          ),
          DownloadedTrack,
          PrefetchHooks Function()
        > {
  $$DownloadedTracksTableTableManager(
    _$AppDatabase db,
    $DownloadedTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadedTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadedTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadedTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String> album = const Value.absent(),
                Value<String> coverId = const Value.absent(),
                Value<String> trackJson = const Value.absent(),
                Value<String> localPath = const Value.absent(),
                Value<String?> coverPath = const Value.absent(),
                Value<String?> lyricsJson = const Value.absent(),
                Value<String> qualityPreset = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<int> bitRate = const Value.absent(),
                Value<int> fileBytes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> bytesReceived = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime> lastPlayedAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadedTracksCompanion(
                serverId: serverId,
                trackId: trackId,
                title: title,
                artist: artist,
                album: album,
                coverId: coverId,
                trackJson: trackJson,
                localPath: localPath,
                coverPath: coverPath,
                lyricsJson: lyricsJson,
                qualityPreset: qualityPreset,
                format: format,
                bitRate: bitRate,
                fileBytes: fileBytes,
                status: status,
                bytesReceived: bytesReceived,
                totalBytes: totalBytes,
                errorMessage: errorMessage,
                addedAt: addedAt,
                lastPlayedAt: lastPlayedAt,
                completedAt: completedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String trackId,
                required String title,
                Value<String> artist = const Value.absent(),
                Value<String> album = const Value.absent(),
                Value<String> coverId = const Value.absent(),
                required String trackJson,
                Value<String> localPath = const Value.absent(),
                Value<String?> coverPath = const Value.absent(),
                Value<String?> lyricsJson = const Value.absent(),
                Value<String> qualityPreset = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<int> bitRate = const Value.absent(),
                Value<int> fileBytes = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> bytesReceived = const Value.absent(),
                Value<int> totalBytes = const Value.absent(),
                Value<String?> errorMessage = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime> lastPlayedAt = const Value.absent(),
                Value<DateTime?> completedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadedTracksCompanion.insert(
                serverId: serverId,
                trackId: trackId,
                title: title,
                artist: artist,
                album: album,
                coverId: coverId,
                trackJson: trackJson,
                localPath: localPath,
                coverPath: coverPath,
                lyricsJson: lyricsJson,
                qualityPreset: qualityPreset,
                format: format,
                bitRate: bitRate,
                fileBytes: fileBytes,
                status: status,
                bytesReceived: bytesReceived,
                totalBytes: totalBytes,
                errorMessage: errorMessage,
                addedAt: addedAt,
                lastPlayedAt: lastPlayedAt,
                completedAt: completedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadedTracksTable, DownloadedTrack>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $DownloadedTracksTable,
                    DownloadedTrack
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadedTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadedTracksTable,
      DownloadedTrack,
      $$DownloadedTracksTableFilterComposer,
      $$DownloadedTracksTableOrderingComposer,
      $$DownloadedTracksTableAnnotationComposer,
      $$DownloadedTracksTableCreateCompanionBuilder,
      $$DownloadedTracksTableUpdateCompanionBuilder,
      (
        DownloadedTrack,
        BaseReferences<_$AppDatabase, $DownloadedTracksTable, DownloadedTrack>,
      ),
      DownloadedTrack,
      PrefetchHooks Function()
    >;
typedef $$DownloadContainersTableCreateCompanionBuilder =
    DownloadContainersCompanion Function({
      required String serverId,
      required String containerType,
      required String containerId,
      required String title,
      Value<String> subtitle,
      Value<String> coverId,
      Value<String> trackIdsJson,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });
typedef $$DownloadContainersTableUpdateCompanionBuilder =
    DownloadContainersCompanion Function({
      Value<String> serverId,
      Value<String> containerType,
      Value<String> containerId,
      Value<String> title,
      Value<String> subtitle,
      Value<String> coverId,
      Value<String> trackIdsJson,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$DownloadContainersTableFilterComposer
    extends Composer<_$AppDatabase, $DownloadContainersTable> {
  $$DownloadContainersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get containerType => $composableBuilder(
    column: $table.containerType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get containerId => $composableBuilder(
    column: $table.containerId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackIdsJson => $composableBuilder(
    column: $table.trackIdsJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadContainersTableOrderingComposer
    extends Composer<_$AppDatabase, $DownloadContainersTable> {
  $$DownloadContainersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get containerType => $composableBuilder(
    column: $table.containerType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get containerId => $composableBuilder(
    column: $table.containerId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get subtitle => $composableBuilder(
    column: $table.subtitle,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackIdsJson => $composableBuilder(
    column: $table.trackIdsJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadContainersTableAnnotationComposer
    extends Composer<_$AppDatabase, $DownloadContainersTable> {
  $$DownloadContainersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get containerType => $composableBuilder(
    column: $table.containerType,
    builder: (column) => column,
  );

  GeneratedColumn<String> get containerId => $composableBuilder(
    column: $table.containerId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get subtitle =>
      $composableBuilder(column: $table.subtitle, builder: (column) => column);

  GeneratedColumn<String> get coverId =>
      $composableBuilder(column: $table.coverId, builder: (column) => column);

  GeneratedColumn<String> get trackIdsJson => $composableBuilder(
    column: $table.trackIdsJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$DownloadContainersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $DownloadContainersTable,
          DownloadContainer,
          $$DownloadContainersTableFilterComposer,
          $$DownloadContainersTableOrderingComposer,
          $$DownloadContainersTableAnnotationComposer,
          $$DownloadContainersTableCreateCompanionBuilder,
          $$DownloadContainersTableUpdateCompanionBuilder,
          (
            DownloadContainer,
            BaseReferences<
              _$AppDatabase,
              $DownloadContainersTable,
              DownloadContainer
            >,
          ),
          DownloadContainer,
          PrefetchHooks Function()
        > {
  $$DownloadContainersTableTableManager(
    _$AppDatabase db,
    $DownloadContainersTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadContainersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadContainersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadContainersTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> containerType = const Value.absent(),
                Value<String> containerId = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> subtitle = const Value.absent(),
                Value<String> coverId = const Value.absent(),
                Value<String> trackIdsJson = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadContainersCompanion(
                serverId: serverId,
                containerType: containerType,
                containerId: containerId,
                title: title,
                subtitle: subtitle,
                coverId: coverId,
                trackIdsJson: trackIdsJson,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String containerType,
                required String containerId,
                required String title,
                Value<String> subtitle = const Value.absent(),
                Value<String> coverId = const Value.absent(),
                Value<String> trackIdsJson = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadContainersCompanion.insert(
                serverId: serverId,
                containerType: containerType,
                containerId: containerId,
                title: title,
                subtitle: subtitle,
                coverId: coverId,
                trackIdsJson: trackIdsJson,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadContainersTable, DownloadContainer>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $DownloadContainersTable,
                    DownloadContainer
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadContainersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $DownloadContainersTable,
      DownloadContainer,
      $$DownloadContainersTableFilterComposer,
      $$DownloadContainersTableOrderingComposer,
      $$DownloadContainersTableAnnotationComposer,
      $$DownloadContainersTableCreateCompanionBuilder,
      $$DownloadContainersTableUpdateCompanionBuilder,
      (
        DownloadContainer,
        BaseReferences<
          _$AppDatabase,
          $DownloadContainersTable,
          DownloadContainer
        >,
      ),
      DownloadContainer,
      PrefetchHooks Function()
    >;
typedef $$UiCacheEntriesTableCreateCompanionBuilder =
    UiCacheEntriesCompanion Function({
      required String scopeKey,
      required String cacheKey,
      required String payloadJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$UiCacheEntriesTableUpdateCompanionBuilder =
    UiCacheEntriesCompanion Function({
      Value<String> scopeKey,
      Value<String> cacheKey,
      Value<String> payloadJson,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$UiCacheEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $UiCacheEntriesTable> {
  $$UiCacheEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UiCacheEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $UiCacheEntriesTable> {
  $$UiCacheEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get scopeKey => $composableBuilder(
    column: $table.scopeKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get cacheKey => $composableBuilder(
    column: $table.cacheKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UiCacheEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $UiCacheEntriesTable> {
  $$UiCacheEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get scopeKey =>
      $composableBuilder(column: $table.scopeKey, builder: (column) => column);

  GeneratedColumn<String> get cacheKey =>
      $composableBuilder(column: $table.cacheKey, builder: (column) => column);

  GeneratedColumn<String> get payloadJson => $composableBuilder(
    column: $table.payloadJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$UiCacheEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $UiCacheEntriesTable,
          UiCacheEntry,
          $$UiCacheEntriesTableFilterComposer,
          $$UiCacheEntriesTableOrderingComposer,
          $$UiCacheEntriesTableAnnotationComposer,
          $$UiCacheEntriesTableCreateCompanionBuilder,
          $$UiCacheEntriesTableUpdateCompanionBuilder,
          (
            UiCacheEntry,
            BaseReferences<_$AppDatabase, $UiCacheEntriesTable, UiCacheEntry>,
          ),
          UiCacheEntry,
          PrefetchHooks Function()
        > {
  $$UiCacheEntriesTableTableManager(
    _$AppDatabase db,
    $UiCacheEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UiCacheEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UiCacheEntriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UiCacheEntriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> scopeKey = const Value.absent(),
                Value<String> cacheKey = const Value.absent(),
                Value<String> payloadJson = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UiCacheEntriesCompanion(
                scopeKey: scopeKey,
                cacheKey: cacheKey,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String scopeKey,
                required String cacheKey,
                required String payloadJson,
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UiCacheEntriesCompanion.insert(
                scopeKey: scopeKey,
                cacheKey: cacheKey,
                payloadJson: payloadJson,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UiCacheEntriesTable, UiCacheEntry>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $UiCacheEntriesTable,
                    UiCacheEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UiCacheEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $UiCacheEntriesTable,
      UiCacheEntry,
      $$UiCacheEntriesTableFilterComposer,
      $$UiCacheEntriesTableOrderingComposer,
      $$UiCacheEntriesTableAnnotationComposer,
      $$UiCacheEntriesTableCreateCompanionBuilder,
      $$UiCacheEntriesTableUpdateCompanionBuilder,
      (
        UiCacheEntry,
        BaseReferences<_$AppDatabase, $UiCacheEntriesTable, UiCacheEntry>,
      ),
      UiCacheEntry,
      PrefetchHooks Function()
    >;
typedef $$PendingScrobblesTableCreateCompanionBuilder =
    PendingScrobblesCompanion Function({
      Value<int> id,
      required String serverId,
      required String trackId,
      required int timestampMs,
      Value<bool> submission,
      required int createdAtMs,
    });
typedef $$PendingScrobblesTableUpdateCompanionBuilder =
    PendingScrobblesCompanion Function({
      Value<int> id,
      Value<String> serverId,
      Value<String> trackId,
      Value<int> timestampMs,
      Value<bool> submission,
      Value<int> createdAtMs,
    });

class $$PendingScrobblesTableFilterComposer
    extends Composer<_$AppDatabase, $PendingScrobblesTable> {
  $$PendingScrobblesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get submission => $composableBuilder(
    column: $table.submission,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PendingScrobblesTableOrderingComposer
    extends Composer<_$AppDatabase, $PendingScrobblesTable> {
  $$PendingScrobblesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get submission => $composableBuilder(
    column: $table.submission,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PendingScrobblesTableAnnotationComposer
    extends Composer<_$AppDatabase, $PendingScrobblesTable> {
  $$PendingScrobblesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get timestampMs => $composableBuilder(
    column: $table.timestampMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get submission => $composableBuilder(
    column: $table.submission,
    builder: (column) => column,
  );

  GeneratedColumn<int> get createdAtMs => $composableBuilder(
    column: $table.createdAtMs,
    builder: (column) => column,
  );
}

class $$PendingScrobblesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $PendingScrobblesTable,
          PendingScrobble,
          $$PendingScrobblesTableFilterComposer,
          $$PendingScrobblesTableOrderingComposer,
          $$PendingScrobblesTableAnnotationComposer,
          $$PendingScrobblesTableCreateCompanionBuilder,
          $$PendingScrobblesTableUpdateCompanionBuilder,
          (
            PendingScrobble,
            BaseReferences<
              _$AppDatabase,
              $PendingScrobblesTable,
              PendingScrobble
            >,
          ),
          PendingScrobble,
          PrefetchHooks Function()
        > {
  $$PendingScrobblesTableTableManager(
    _$AppDatabase db,
    $PendingScrobblesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PendingScrobblesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PendingScrobblesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PendingScrobblesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> timestampMs = const Value.absent(),
                Value<bool> submission = const Value.absent(),
                Value<int> createdAtMs = const Value.absent(),
              }) => PendingScrobblesCompanion(
                id: id,
                serverId: serverId,
                trackId: trackId,
                timestampMs: timestampMs,
                submission: submission,
                createdAtMs: createdAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String serverId,
                required String trackId,
                required int timestampMs,
                Value<bool> submission = const Value.absent(),
                required int createdAtMs,
              }) => PendingScrobblesCompanion.insert(
                id: id,
                serverId: serverId,
                trackId: trackId,
                timestampMs: timestampMs,
                submission: submission,
                createdAtMs: createdAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PendingScrobblesTable, PendingScrobble>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $PendingScrobblesTable,
                    PendingScrobble
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PendingScrobblesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $PendingScrobblesTable,
      PendingScrobble,
      $$PendingScrobblesTableFilterComposer,
      $$PendingScrobblesTableOrderingComposer,
      $$PendingScrobblesTableAnnotationComposer,
      $$PendingScrobblesTableCreateCompanionBuilder,
      $$PendingScrobblesTableUpdateCompanionBuilder,
      (
        PendingScrobble,
        BaseReferences<_$AppDatabase, $PendingScrobblesTable, PendingScrobble>,
      ),
      PendingScrobble,
      PrefetchHooks Function()
    >;
typedef $$LocalFoldersTableCreateCompanionBuilder =
    LocalFoldersCompanion Function({
      required String id,
      required String name,
      required String path,
      Value<bool> enabled,
      Value<DateTime> addedAt,
      Value<DateTime?> lastScannedAt,
      Value<int> trackCount,
      Value<int> rowid,
    });
typedef $$LocalFoldersTableUpdateCompanionBuilder =
    LocalFoldersCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> path,
      Value<bool> enabled,
      Value<DateTime> addedAt,
      Value<DateTime?> lastScannedAt,
      Value<int> trackCount,
      Value<int> rowid,
    });

class $$LocalFoldersTableFilterComposer
    extends Composer<_$AppDatabase, $LocalFoldersTable> {
  $$LocalFoldersTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastScannedAt => $composableBuilder(
    column: $table.lastScannedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalFoldersTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalFoldersTable> {
  $$LocalFoldersTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get path => $composableBuilder(
    column: $table.path,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get enabled => $composableBuilder(
    column: $table.enabled,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastScannedAt => $composableBuilder(
    column: $table.lastScannedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalFoldersTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalFoldersTable> {
  $$LocalFoldersTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get path =>
      $composableBuilder(column: $table.path, builder: (column) => column);

  GeneratedColumn<bool> get enabled =>
      $composableBuilder(column: $table.enabled, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastScannedAt => $composableBuilder(
    column: $table.lastScannedAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => column,
  );
}

class $$LocalFoldersTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalFoldersTable,
          LocalFolder,
          $$LocalFoldersTableFilterComposer,
          $$LocalFoldersTableOrderingComposer,
          $$LocalFoldersTableAnnotationComposer,
          $$LocalFoldersTableCreateCompanionBuilder,
          $$LocalFoldersTableUpdateCompanionBuilder,
          (
            LocalFolder,
            BaseReferences<_$AppDatabase, $LocalFoldersTable, LocalFolder>,
          ),
          LocalFolder,
          PrefetchHooks Function()
        > {
  $$LocalFoldersTableTableManager(_$AppDatabase db, $LocalFoldersTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalFoldersTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalFoldersTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalFoldersTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> path = const Value.absent(),
                Value<bool> enabled = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime?> lastScannedAt = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalFoldersCompanion(
                id: id,
                name: name,
                path: path,
                enabled: enabled,
                addedAt: addedAt,
                lastScannedAt: lastScannedAt,
                trackCount: trackCount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                required String path,
                Value<bool> enabled = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime?> lastScannedAt = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalFoldersCompanion.insert(
                id: id,
                name: name,
                path: path,
                enabled: enabled,
                addedAt: addedAt,
                lastScannedAt: lastScannedAt,
                trackCount: trackCount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalFoldersTable, LocalFolder>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalFoldersTable,
                    LocalFolder
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalFoldersTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalFoldersTable,
      LocalFolder,
      $$LocalFoldersTableFilterComposer,
      $$LocalFoldersTableOrderingComposer,
      $$LocalFoldersTableAnnotationComposer,
      $$LocalFoldersTableCreateCompanionBuilder,
      $$LocalFoldersTableUpdateCompanionBuilder,
      (
        LocalFolder,
        BaseReferences<_$AppDatabase, $LocalFoldersTable, LocalFolder>,
      ),
      LocalFolder,
      PrefetchHooks Function()
    >;
typedef $$LocalTracksTableCreateCompanionBuilder =
    LocalTracksCompanion Function({
      required String id,
      required String folderId,
      required String filePath,
      Value<String> relativePath,
      Value<int> fileSize,
      Value<int> modifiedAtMs,
      required String title,
      Value<String> artist,
      Value<String> albumArtist,
      Value<String> album,
      Value<String> artistId,
      Value<String> albumId,
      Value<String> genre,
      Value<int> year,
      Value<int> trackNumber,
      Value<int> discNumber,
      Value<int> durationSec,
      Value<int> bitRate,
      Value<int?> sampleRate,
      Value<int?> bitDepth,
      Value<int?> channels,
      Value<String> suffix,
      Value<String> contentType,
      Value<double?> rgTrackGain,
      Value<double?> rgAlbumGain,
      Value<double?> rgTrackPeak,
      Value<double?> rgAlbumPeak,
      Value<String> coverId,
      Value<String?> coverPath,
      Value<String?> embeddedLyrics,
      Value<bool> starred,
      Value<DateTime?> starredAt,
      Value<int> userRating,
      Value<int> playCount,
      Value<DateTime?> lastPlayedAt,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });
typedef $$LocalTracksTableUpdateCompanionBuilder =
    LocalTracksCompanion Function({
      Value<String> id,
      Value<String> folderId,
      Value<String> filePath,
      Value<String> relativePath,
      Value<int> fileSize,
      Value<int> modifiedAtMs,
      Value<String> title,
      Value<String> artist,
      Value<String> albumArtist,
      Value<String> album,
      Value<String> artistId,
      Value<String> albumId,
      Value<String> genre,
      Value<int> year,
      Value<int> trackNumber,
      Value<int> discNumber,
      Value<int> durationSec,
      Value<int> bitRate,
      Value<int?> sampleRate,
      Value<int?> bitDepth,
      Value<int?> channels,
      Value<String> suffix,
      Value<String> contentType,
      Value<double?> rgTrackGain,
      Value<double?> rgAlbumGain,
      Value<double?> rgTrackPeak,
      Value<double?> rgAlbumPeak,
      Value<String> coverId,
      Value<String?> coverPath,
      Value<String?> embeddedLyrics,
      Value<bool> starred,
      Value<DateTime?> starredAt,
      Value<int> userRating,
      Value<int> playCount,
      Value<DateTime?> lastPlayedAt,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$LocalTracksTableFilterComposer
    extends Composer<_$AppDatabase, $LocalTracksTable> {
  $$LocalTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get relativePath => $composableBuilder(
    column: $table.relativePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get modifiedAtMs => $composableBuilder(
    column: $table.modifiedAtMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitRate => $composableBuilder(
    column: $table.bitRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitDepth => $composableBuilder(
    column: $table.bitDepth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get suffix => $composableBuilder(
    column: $table.suffix,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rgTrackGain => $composableBuilder(
    column: $table.rgTrackGain,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rgAlbumGain => $composableBuilder(
    column: $table.rgAlbumGain,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rgTrackPeak => $composableBuilder(
    column: $table.rgTrackPeak,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get rgAlbumPeak => $composableBuilder(
    column: $table.rgAlbumPeak,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get coverPath => $composableBuilder(
    column: $table.coverPath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get embeddedLyrics => $composableBuilder(
    column: $table.embeddedLyrics,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get starred => $composableBuilder(
    column: $table.starred,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get starredAt => $composableBuilder(
    column: $table.starredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get userRating => $composableBuilder(
    column: $table.userRating,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalTracksTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalTracksTable> {
  $$LocalTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderId => $composableBuilder(
    column: $table.folderId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get relativePath => $composableBuilder(
    column: $table.relativePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get modifiedAtMs => $composableBuilder(
    column: $table.modifiedAtMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artist => $composableBuilder(
    column: $table.artist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get album => $composableBuilder(
    column: $table.album,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genre => $composableBuilder(
    column: $table.genre,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitRate => $composableBuilder(
    column: $table.bitRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitDepth => $composableBuilder(
    column: $table.bitDepth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get suffix => $composableBuilder(
    column: $table.suffix,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rgTrackGain => $composableBuilder(
    column: $table.rgTrackGain,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rgAlbumGain => $composableBuilder(
    column: $table.rgAlbumGain,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rgTrackPeak => $composableBuilder(
    column: $table.rgTrackPeak,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get rgAlbumPeak => $composableBuilder(
    column: $table.rgAlbumPeak,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverId => $composableBuilder(
    column: $table.coverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get coverPath => $composableBuilder(
    column: $table.coverPath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get embeddedLyrics => $composableBuilder(
    column: $table.embeddedLyrics,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get starred => $composableBuilder(
    column: $table.starred,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get starredAt => $composableBuilder(
    column: $table.starredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get userRating => $composableBuilder(
    column: $table.userRating,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalTracksTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalTracksTable> {
  $$LocalTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get folderId =>
      $composableBuilder(column: $table.folderId, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get relativePath => $composableBuilder(
    column: $table.relativePath,
    builder: (column) => column,
  );

  GeneratedColumn<int> get fileSize =>
      $composableBuilder(column: $table.fileSize, builder: (column) => column);

  GeneratedColumn<int> get modifiedAtMs => $composableBuilder(
    column: $table.modifiedAtMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get artist =>
      $composableBuilder(column: $table.artist, builder: (column) => column);

  GeneratedColumn<String> get albumArtist => $composableBuilder(
    column: $table.albumArtist,
    builder: (column) => column,
  );

  GeneratedColumn<String> get album =>
      $composableBuilder(column: $table.album, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get genre =>
      $composableBuilder(column: $table.genre, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get durationSec => $composableBuilder(
    column: $table.durationSec,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bitRate =>
      $composableBuilder(column: $table.bitRate, builder: (column) => column);

  GeneratedColumn<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bitDepth =>
      $composableBuilder(column: $table.bitDepth, builder: (column) => column);

  GeneratedColumn<int> get channels =>
      $composableBuilder(column: $table.channels, builder: (column) => column);

  GeneratedColumn<String> get suffix =>
      $composableBuilder(column: $table.suffix, builder: (column) => column);

  GeneratedColumn<String> get contentType => $composableBuilder(
    column: $table.contentType,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rgTrackGain => $composableBuilder(
    column: $table.rgTrackGain,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rgAlbumGain => $composableBuilder(
    column: $table.rgAlbumGain,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rgTrackPeak => $composableBuilder(
    column: $table.rgTrackPeak,
    builder: (column) => column,
  );

  GeneratedColumn<double> get rgAlbumPeak => $composableBuilder(
    column: $table.rgAlbumPeak,
    builder: (column) => column,
  );

  GeneratedColumn<String> get coverId =>
      $composableBuilder(column: $table.coverId, builder: (column) => column);

  GeneratedColumn<String> get coverPath =>
      $composableBuilder(column: $table.coverPath, builder: (column) => column);

  GeneratedColumn<String> get embeddedLyrics => $composableBuilder(
    column: $table.embeddedLyrics,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get starred =>
      $composableBuilder(column: $table.starred, builder: (column) => column);

  GeneratedColumn<DateTime> get starredAt =>
      $composableBuilder(column: $table.starredAt, builder: (column) => column);

  GeneratedColumn<int> get userRating => $composableBuilder(
    column: $table.userRating,
    builder: (column) => column,
  );

  GeneratedColumn<int> get playCount =>
      $composableBuilder(column: $table.playCount, builder: (column) => column);

  GeneratedColumn<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$LocalTracksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalTracksTable,
          LocalTrack,
          $$LocalTracksTableFilterComposer,
          $$LocalTracksTableOrderingComposer,
          $$LocalTracksTableAnnotationComposer,
          $$LocalTracksTableCreateCompanionBuilder,
          $$LocalTracksTableUpdateCompanionBuilder,
          (
            LocalTrack,
            BaseReferences<_$AppDatabase, $LocalTracksTable, LocalTrack>,
          ),
          LocalTrack,
          PrefetchHooks Function()
        > {
  $$LocalTracksTableTableManager(_$AppDatabase db, $LocalTracksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> folderId = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<String> relativePath = const Value.absent(),
                Value<int> fileSize = const Value.absent(),
                Value<int> modifiedAtMs = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String> artist = const Value.absent(),
                Value<String> albumArtist = const Value.absent(),
                Value<String> album = const Value.absent(),
                Value<String> artistId = const Value.absent(),
                Value<String> albumId = const Value.absent(),
                Value<String> genre = const Value.absent(),
                Value<int> year = const Value.absent(),
                Value<int> trackNumber = const Value.absent(),
                Value<int> discNumber = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<int> bitRate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<int?> bitDepth = const Value.absent(),
                Value<int?> channels = const Value.absent(),
                Value<String> suffix = const Value.absent(),
                Value<String> contentType = const Value.absent(),
                Value<double?> rgTrackGain = const Value.absent(),
                Value<double?> rgAlbumGain = const Value.absent(),
                Value<double?> rgTrackPeak = const Value.absent(),
                Value<double?> rgAlbumPeak = const Value.absent(),
                Value<String> coverId = const Value.absent(),
                Value<String?> coverPath = const Value.absent(),
                Value<String?> embeddedLyrics = const Value.absent(),
                Value<bool> starred = const Value.absent(),
                Value<DateTime?> starredAt = const Value.absent(),
                Value<int> userRating = const Value.absent(),
                Value<int> playCount = const Value.absent(),
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTracksCompanion(
                id: id,
                folderId: folderId,
                filePath: filePath,
                relativePath: relativePath,
                fileSize: fileSize,
                modifiedAtMs: modifiedAtMs,
                title: title,
                artist: artist,
                albumArtist: albumArtist,
                album: album,
                artistId: artistId,
                albumId: albumId,
                genre: genre,
                year: year,
                trackNumber: trackNumber,
                discNumber: discNumber,
                durationSec: durationSec,
                bitRate: bitRate,
                sampleRate: sampleRate,
                bitDepth: bitDepth,
                channels: channels,
                suffix: suffix,
                contentType: contentType,
                rgTrackGain: rgTrackGain,
                rgAlbumGain: rgAlbumGain,
                rgTrackPeak: rgTrackPeak,
                rgAlbumPeak: rgAlbumPeak,
                coverId: coverId,
                coverPath: coverPath,
                embeddedLyrics: embeddedLyrics,
                starred: starred,
                starredAt: starredAt,
                userRating: userRating,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String folderId,
                required String filePath,
                Value<String> relativePath = const Value.absent(),
                Value<int> fileSize = const Value.absent(),
                Value<int> modifiedAtMs = const Value.absent(),
                required String title,
                Value<String> artist = const Value.absent(),
                Value<String> albumArtist = const Value.absent(),
                Value<String> album = const Value.absent(),
                Value<String> artistId = const Value.absent(),
                Value<String> albumId = const Value.absent(),
                Value<String> genre = const Value.absent(),
                Value<int> year = const Value.absent(),
                Value<int> trackNumber = const Value.absent(),
                Value<int> discNumber = const Value.absent(),
                Value<int> durationSec = const Value.absent(),
                Value<int> bitRate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<int?> bitDepth = const Value.absent(),
                Value<int?> channels = const Value.absent(),
                Value<String> suffix = const Value.absent(),
                Value<String> contentType = const Value.absent(),
                Value<double?> rgTrackGain = const Value.absent(),
                Value<double?> rgAlbumGain = const Value.absent(),
                Value<double?> rgTrackPeak = const Value.absent(),
                Value<double?> rgAlbumPeak = const Value.absent(),
                Value<String> coverId = const Value.absent(),
                Value<String?> coverPath = const Value.absent(),
                Value<String?> embeddedLyrics = const Value.absent(),
                Value<bool> starred = const Value.absent(),
                Value<DateTime?> starredAt = const Value.absent(),
                Value<int> userRating = const Value.absent(),
                Value<int> playCount = const Value.absent(),
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTracksCompanion.insert(
                id: id,
                folderId: folderId,
                filePath: filePath,
                relativePath: relativePath,
                fileSize: fileSize,
                modifiedAtMs: modifiedAtMs,
                title: title,
                artist: artist,
                albumArtist: albumArtist,
                album: album,
                artistId: artistId,
                albumId: albumId,
                genre: genre,
                year: year,
                trackNumber: trackNumber,
                discNumber: discNumber,
                durationSec: durationSec,
                bitRate: bitRate,
                sampleRate: sampleRate,
                bitDepth: bitDepth,
                channels: channels,
                suffix: suffix,
                contentType: contentType,
                rgTrackGain: rgTrackGain,
                rgAlbumGain: rgAlbumGain,
                rgTrackPeak: rgTrackPeak,
                rgAlbumPeak: rgAlbumPeak,
                coverId: coverId,
                coverPath: coverPath,
                embeddedLyrics: embeddedLyrics,
                starred: starred,
                starredAt: starredAt,
                userRating: userRating,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalTracksTable, LocalTrack>(table),
                  BaseReferences<_$AppDatabase, $LocalTracksTable, LocalTrack>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalTracksTable,
      LocalTrack,
      $$LocalTracksTableFilterComposer,
      $$LocalTracksTableOrderingComposer,
      $$LocalTracksTableAnnotationComposer,
      $$LocalTracksTableCreateCompanionBuilder,
      $$LocalTracksTableUpdateCompanionBuilder,
      (
        LocalTrack,
        BaseReferences<_$AppDatabase, $LocalTracksTable, LocalTrack>,
      ),
      LocalTrack,
      PrefetchHooks Function()
    >;
typedef $$LocalPlaylistsTableCreateCompanionBuilder =
    LocalPlaylistsCompanion Function({
      required String id,
      required String name,
      Value<String> comment,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });
typedef $$LocalPlaylistsTableUpdateCompanionBuilder =
    LocalPlaylistsCompanion Function({
      Value<String> id,
      Value<String> name,
      Value<String> comment,
      Value<DateTime> createdAt,
      Value<DateTime> updatedAt,
      Value<int> rowid,
    });

class $$LocalPlaylistsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalPlaylistsTable> {
  $$LocalPlaylistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPlaylistsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalPlaylistsTable> {
  $$LocalPlaylistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get comment => $composableBuilder(
    column: $table.comment,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get updatedAt => $composableBuilder(
    column: $table.updatedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPlaylistsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalPlaylistsTable> {
  $$LocalPlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get comment =>
      $composableBuilder(column: $table.comment, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get updatedAt =>
      $composableBuilder(column: $table.updatedAt, builder: (column) => column);
}

class $$LocalPlaylistsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalPlaylistsTable,
          LocalPlaylist,
          $$LocalPlaylistsTableFilterComposer,
          $$LocalPlaylistsTableOrderingComposer,
          $$LocalPlaylistsTableAnnotationComposer,
          $$LocalPlaylistsTableCreateCompanionBuilder,
          $$LocalPlaylistsTableUpdateCompanionBuilder,
          (
            LocalPlaylist,
            BaseReferences<_$AppDatabase, $LocalPlaylistsTable, LocalPlaylist>,
          ),
          LocalPlaylist,
          PrefetchHooks Function()
        > {
  $$LocalPlaylistsTableTableManager(
    _$AppDatabase db,
    $LocalPlaylistsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalPlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> comment = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistsCompanion(
                id: id,
                name: name,
                comment: comment,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String name,
                Value<String> comment = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<DateTime> updatedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistsCompanion.insert(
                id: id,
                name: name,
                comment: comment,
                createdAt: createdAt,
                updatedAt: updatedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPlaylistsTable, LocalPlaylist>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalPlaylistsTable,
                    LocalPlaylist
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalPlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalPlaylistsTable,
      LocalPlaylist,
      $$LocalPlaylistsTableFilterComposer,
      $$LocalPlaylistsTableOrderingComposer,
      $$LocalPlaylistsTableAnnotationComposer,
      $$LocalPlaylistsTableCreateCompanionBuilder,
      $$LocalPlaylistsTableUpdateCompanionBuilder,
      (
        LocalPlaylist,
        BaseReferences<_$AppDatabase, $LocalPlaylistsTable, LocalPlaylist>,
      ),
      LocalPlaylist,
      PrefetchHooks Function()
    >;
typedef $$LocalPlaylistEntriesTableCreateCompanionBuilder =
    LocalPlaylistEntriesCompanion Function({
      required String playlistId,
      required int position,
      required String trackId,
      Value<int> rowid,
    });
typedef $$LocalPlaylistEntriesTableUpdateCompanionBuilder =
    LocalPlaylistEntriesCompanion Function({
      Value<String> playlistId,
      Value<int> position,
      Value<String> trackId,
      Value<int> rowid,
    });

class $$LocalPlaylistEntriesTableFilterComposer
    extends Composer<_$AppDatabase, $LocalPlaylistEntriesTable> {
  $$LocalPlaylistEntriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPlaylistEntriesTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalPlaylistEntriesTable> {
  $$LocalPlaylistEntriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPlaylistEntriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalPlaylistEntriesTable> {
  $$LocalPlaylistEntriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => column,
  );

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);
}

class $$LocalPlaylistEntriesTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalPlaylistEntriesTable,
          LocalPlaylistEntry,
          $$LocalPlaylistEntriesTableFilterComposer,
          $$LocalPlaylistEntriesTableOrderingComposer,
          $$LocalPlaylistEntriesTableAnnotationComposer,
          $$LocalPlaylistEntriesTableCreateCompanionBuilder,
          $$LocalPlaylistEntriesTableUpdateCompanionBuilder,
          (
            LocalPlaylistEntry,
            BaseReferences<
              _$AppDatabase,
              $LocalPlaylistEntriesTable,
              LocalPlaylistEntry
            >,
          ),
          LocalPlaylistEntry,
          PrefetchHooks Function()
        > {
  $$LocalPlaylistEntriesTableTableManager(
    _$AppDatabase db,
    $LocalPlaylistEntriesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPlaylistEntriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPlaylistEntriesTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalPlaylistEntriesTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> playlistId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistEntriesCompanion(
                playlistId: playlistId,
                position: position,
                trackId: trackId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String playlistId,
                required int position,
                required String trackId,
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistEntriesCompanion.insert(
                playlistId: playlistId,
                position: position,
                trackId: trackId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPlaylistEntriesTable, LocalPlaylistEntry>(
                    table,
                  ),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalPlaylistEntriesTable,
                    LocalPlaylistEntry
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalPlaylistEntriesTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalPlaylistEntriesTable,
      LocalPlaylistEntry,
      $$LocalPlaylistEntriesTableFilterComposer,
      $$LocalPlaylistEntriesTableOrderingComposer,
      $$LocalPlaylistEntriesTableAnnotationComposer,
      $$LocalPlaylistEntriesTableCreateCompanionBuilder,
      $$LocalPlaylistEntriesTableUpdateCompanionBuilder,
      (
        LocalPlaylistEntry,
        BaseReferences<
          _$AppDatabase,
          $LocalPlaylistEntriesTable,
          LocalPlaylistEntry
        >,
      ),
      LocalPlaylistEntry,
      PrefetchHooks Function()
    >;
typedef $$LocalPlayEventsTableCreateCompanionBuilder =
    LocalPlayEventsCompanion Function({
      Value<int> id,
      required String trackId,
      required int playedAtMs,
    });
typedef $$LocalPlayEventsTableUpdateCompanionBuilder =
    LocalPlayEventsCompanion Function({
      Value<int> id,
      Value<String> trackId,
      Value<int> playedAtMs,
    });

class $$LocalPlayEventsTableFilterComposer
    extends Composer<_$AppDatabase, $LocalPlayEventsTable> {
  $$LocalPlayEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playedAtMs => $composableBuilder(
    column: $table.playedAtMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPlayEventsTableOrderingComposer
    extends Composer<_$AppDatabase, $LocalPlayEventsTable> {
  $$LocalPlayEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playedAtMs => $composableBuilder(
    column: $table.playedAtMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPlayEventsTableAnnotationComposer
    extends Composer<_$AppDatabase, $LocalPlayEventsTable> {
  $$LocalPlayEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get playedAtMs => $composableBuilder(
    column: $table.playedAtMs,
    builder: (column) => column,
  );
}

class $$LocalPlayEventsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $LocalPlayEventsTable,
          LocalPlayEvent,
          $$LocalPlayEventsTableFilterComposer,
          $$LocalPlayEventsTableOrderingComposer,
          $$LocalPlayEventsTableAnnotationComposer,
          $$LocalPlayEventsTableCreateCompanionBuilder,
          $$LocalPlayEventsTableUpdateCompanionBuilder,
          (
            LocalPlayEvent,
            BaseReferences<
              _$AppDatabase,
              $LocalPlayEventsTable,
              LocalPlayEvent
            >,
          ),
          LocalPlayEvent,
          PrefetchHooks Function()
        > {
  $$LocalPlayEventsTableTableManager(
    _$AppDatabase db,
    $LocalPlayEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPlayEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPlayEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalPlayEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> playedAtMs = const Value.absent(),
              }) => LocalPlayEventsCompanion(
                id: id,
                trackId: trackId,
                playedAtMs: playedAtMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String trackId,
                required int playedAtMs,
              }) => LocalPlayEventsCompanion.insert(
                id: id,
                trackId: trackId,
                playedAtMs: playedAtMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPlayEventsTable, LocalPlayEvent>(table),
                  BaseReferences<
                    _$AppDatabase,
                    $LocalPlayEventsTable,
                    LocalPlayEvent
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalPlayEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $LocalPlayEventsTable,
      LocalPlayEvent,
      $$LocalPlayEventsTableFilterComposer,
      $$LocalPlayEventsTableOrderingComposer,
      $$LocalPlayEventsTableAnnotationComposer,
      $$LocalPlayEventsTableCreateCompanionBuilder,
      $$LocalPlayEventsTableUpdateCompanionBuilder,
      (
        LocalPlayEvent,
        BaseReferences<_$AppDatabase, $LocalPlayEventsTable, LocalPlayEvent>,
      ),
      LocalPlayEvent,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$ServersTableTableManager get servers =>
      $$ServersTableTableManager(_db, _db.servers);
  $$KvSettingsTableTableManager get kvSettings =>
      $$KvSettingsTableTableManager(_db, _db.kvSettings);
  $$AppLogsTableTableManager get appLogs =>
      $$AppLogsTableTableManager(_db, _db.appLogs);
  $$DownloadedTracksTableTableManager get downloadedTracks =>
      $$DownloadedTracksTableTableManager(_db, _db.downloadedTracks);
  $$DownloadContainersTableTableManager get downloadContainers =>
      $$DownloadContainersTableTableManager(_db, _db.downloadContainers);
  $$UiCacheEntriesTableTableManager get uiCacheEntries =>
      $$UiCacheEntriesTableTableManager(_db, _db.uiCacheEntries);
  $$PendingScrobblesTableTableManager get pendingScrobbles =>
      $$PendingScrobblesTableTableManager(_db, _db.pendingScrobbles);
  $$LocalFoldersTableTableManager get localFolders =>
      $$LocalFoldersTableTableManager(_db, _db.localFolders);
  $$LocalTracksTableTableManager get localTracks =>
      $$LocalTracksTableTableManager(_db, _db.localTracks);
  $$LocalPlaylistsTableTableManager get localPlaylists =>
      $$LocalPlaylistsTableTableManager(_db, _db.localPlaylists);
  $$LocalPlaylistEntriesTableTableManager get localPlaylistEntries =>
      $$LocalPlaylistEntriesTableTableManager(_db, _db.localPlaylistEntries);
  $$LocalPlayEventsTableTableManager get localPlayEvents =>
      $$LocalPlayEventsTableTableManager(_db, _db.localPlayEvents);
}
