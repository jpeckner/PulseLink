// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'pulselink_database.dart';

// ignore_for_file: type=lint
class $ReadingsTable extends Readings
    with TableInfo<$ReadingsTable, ReadingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ReadingsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _measuredAtMeta = const VerificationMeta(
    'measuredAt',
  );
  @override
  late final GeneratedColumn<int> measuredAt = GeneratedColumn<int>(
    'measured_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _beatsPerMinuteMeta = const VerificationMeta(
    'beatsPerMinute',
  );
  @override
  late final GeneratedColumn<int> beatsPerMinute = GeneratedColumn<int>(
    'beats_per_minute',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _skinContactMeta = const VerificationMeta(
    'skinContact',
  );
  @override
  late final GeneratedColumn<String> skinContact = GeneratedColumn<String>(
    'skin_contact',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unavailableReasonMeta = const VerificationMeta(
    'unavailableReason',
  );
  @override
  late final GeneratedColumn<String> unavailableReason =
      GeneratedColumn<String>(
        'unavailable_reason',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    measuredAt,
    beatsPerMinute,
    skinContact,
    unavailableReason,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'readings';
  @override
  VerificationContext validateIntegrity(
    Insertable<ReadingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('measured_at')) {
      context.handle(
        _measuredAtMeta,
        measuredAt.isAcceptableOrUnknown(data['measured_at']!, _measuredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_measuredAtMeta);
    }
    if (data.containsKey('beats_per_minute')) {
      context.handle(
        _beatsPerMinuteMeta,
        beatsPerMinute.isAcceptableOrUnknown(
          data['beats_per_minute']!,
          _beatsPerMinuteMeta,
        ),
      );
    }
    if (data.containsKey('skin_contact')) {
      context.handle(
        _skinContactMeta,
        skinContact.isAcceptableOrUnknown(
          data['skin_contact']!,
          _skinContactMeta,
        ),
      );
    }
    if (data.containsKey('unavailable_reason')) {
      context.handle(
        _unavailableReasonMeta,
        unavailableReason.isAcceptableOrUnknown(
          data['unavailable_reason']!,
          _unavailableReasonMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ReadingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ReadingRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      measuredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}measured_at'],
      )!,
      beatsPerMinute: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}beats_per_minute'],
      ),
      skinContact: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}skin_contact'],
      ),
      unavailableReason: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unavailable_reason'],
      ),
    );
  }

  @override
  $ReadingsTable createAlias(String alias) {
    return $ReadingsTable(attachedDatabase, alias);
  }
}

class ReadingRow extends DataClass implements Insertable<ReadingRow> {
  final int id;

  /// When it was measured, in microseconds since the epoch, UTC.
  final int measuredAt;

  /// The bpm, for a measured sample only.
  final int? beatsPerMinute;

  /// A SkinContact's name, for a measured sample only.
  final String? skinContact;

  /// A HeartRateUnavailableReason's name, for an unavailable sample only.
  final String? unavailableReason;
  const ReadingRow({
    required this.id,
    required this.measuredAt,
    this.beatsPerMinute,
    this.skinContact,
    this.unavailableReason,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['measured_at'] = Variable<int>(measuredAt);
    if (!nullToAbsent || beatsPerMinute != null) {
      map['beats_per_minute'] = Variable<int>(beatsPerMinute);
    }
    if (!nullToAbsent || skinContact != null) {
      map['skin_contact'] = Variable<String>(skinContact);
    }
    if (!nullToAbsent || unavailableReason != null) {
      map['unavailable_reason'] = Variable<String>(unavailableReason);
    }
    return map;
  }

  ReadingsCompanion toCompanion(bool nullToAbsent) {
    return ReadingsCompanion(
      id: Value(id),
      measuredAt: Value(measuredAt),
      beatsPerMinute: beatsPerMinute == null && nullToAbsent
          ? const Value.absent()
          : Value(beatsPerMinute),
      skinContact: skinContact == null && nullToAbsent
          ? const Value.absent()
          : Value(skinContact),
      unavailableReason: unavailableReason == null && nullToAbsent
          ? const Value.absent()
          : Value(unavailableReason),
    );
  }

  factory ReadingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ReadingRow(
      id: serializer.fromJson<int>(json['id']),
      measuredAt: serializer.fromJson<int>(json['measuredAt']),
      beatsPerMinute: serializer.fromJson<int?>(json['beatsPerMinute']),
      skinContact: serializer.fromJson<String?>(json['skinContact']),
      unavailableReason: serializer.fromJson<String?>(
        json['unavailableReason'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'measuredAt': serializer.toJson<int>(measuredAt),
      'beatsPerMinute': serializer.toJson<int?>(beatsPerMinute),
      'skinContact': serializer.toJson<String?>(skinContact),
      'unavailableReason': serializer.toJson<String?>(unavailableReason),
    };
  }

  ReadingRow copyWith({
    int? id,
    int? measuredAt,
    Value<int?> beatsPerMinute = const Value.absent(),
    Value<String?> skinContact = const Value.absent(),
    Value<String?> unavailableReason = const Value.absent(),
  }) => ReadingRow(
    id: id ?? this.id,
    measuredAt: measuredAt ?? this.measuredAt,
    beatsPerMinute: beatsPerMinute.present
        ? beatsPerMinute.value
        : this.beatsPerMinute,
    skinContact: skinContact.present ? skinContact.value : this.skinContact,
    unavailableReason: unavailableReason.present
        ? unavailableReason.value
        : this.unavailableReason,
  );
  ReadingRow copyWithCompanion(ReadingsCompanion data) {
    return ReadingRow(
      id: data.id.present ? data.id.value : this.id,
      measuredAt: data.measuredAt.present
          ? data.measuredAt.value
          : this.measuredAt,
      beatsPerMinute: data.beatsPerMinute.present
          ? data.beatsPerMinute.value
          : this.beatsPerMinute,
      skinContact: data.skinContact.present
          ? data.skinContact.value
          : this.skinContact,
      unavailableReason: data.unavailableReason.present
          ? data.unavailableReason.value
          : this.unavailableReason,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ReadingRow(')
          ..write('id: $id, ')
          ..write('measuredAt: $measuredAt, ')
          ..write('beatsPerMinute: $beatsPerMinute, ')
          ..write('skinContact: $skinContact, ')
          ..write('unavailableReason: $unavailableReason')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    measuredAt,
    beatsPerMinute,
    skinContact,
    unavailableReason,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ReadingRow &&
          other.id == this.id &&
          other.measuredAt == this.measuredAt &&
          other.beatsPerMinute == this.beatsPerMinute &&
          other.skinContact == this.skinContact &&
          other.unavailableReason == this.unavailableReason);
}

class ReadingsCompanion extends UpdateCompanion<ReadingRow> {
  final Value<int> id;
  final Value<int> measuredAt;
  final Value<int?> beatsPerMinute;
  final Value<String?> skinContact;
  final Value<String?> unavailableReason;
  const ReadingsCompanion({
    this.id = const Value.absent(),
    this.measuredAt = const Value.absent(),
    this.beatsPerMinute = const Value.absent(),
    this.skinContact = const Value.absent(),
    this.unavailableReason = const Value.absent(),
  });
  ReadingsCompanion.insert({
    this.id = const Value.absent(),
    required int measuredAt,
    this.beatsPerMinute = const Value.absent(),
    this.skinContact = const Value.absent(),
    this.unavailableReason = const Value.absent(),
  }) : measuredAt = Value(measuredAt);
  static Insertable<ReadingRow> custom({
    Expression<int>? id,
    Expression<int>? measuredAt,
    Expression<int>? beatsPerMinute,
    Expression<String>? skinContact,
    Expression<String>? unavailableReason,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (measuredAt != null) 'measured_at': measuredAt,
      if (beatsPerMinute != null) 'beats_per_minute': beatsPerMinute,
      if (skinContact != null) 'skin_contact': skinContact,
      if (unavailableReason != null) 'unavailable_reason': unavailableReason,
    });
  }

  ReadingsCompanion copyWith({
    Value<int>? id,
    Value<int>? measuredAt,
    Value<int?>? beatsPerMinute,
    Value<String?>? skinContact,
    Value<String?>? unavailableReason,
  }) {
    return ReadingsCompanion(
      id: id ?? this.id,
      measuredAt: measuredAt ?? this.measuredAt,
      beatsPerMinute: beatsPerMinute ?? this.beatsPerMinute,
      skinContact: skinContact ?? this.skinContact,
      unavailableReason: unavailableReason ?? this.unavailableReason,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (measuredAt.present) {
      map['measured_at'] = Variable<int>(measuredAt.value);
    }
    if (beatsPerMinute.present) {
      map['beats_per_minute'] = Variable<int>(beatsPerMinute.value);
    }
    if (skinContact.present) {
      map['skin_contact'] = Variable<String>(skinContact.value);
    }
    if (unavailableReason.present) {
      map['unavailable_reason'] = Variable<String>(unavailableReason.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ReadingsCompanion(')
          ..write('id: $id, ')
          ..write('measuredAt: $measuredAt, ')
          ..write('beatsPerMinute: $beatsPerMinute, ')
          ..write('skinContact: $skinContact, ')
          ..write('unavailableReason: $unavailableReason')
          ..write(')'))
        .toString();
  }
}

class $RrIntervalsTable extends RrIntervals
    with TableInfo<$RrIntervalsTable, RrIntervalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RrIntervalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _readingIdMeta = const VerificationMeta(
    'readingId',
  );
  @override
  late final GeneratedColumn<int> readingId = GeneratedColumn<int>(
    'reading_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES readings (id) ON DELETE CASCADE',
    ),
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
  static const VerificationMeta _microsecondsMeta = const VerificationMeta(
    'microseconds',
  );
  @override
  late final GeneratedColumn<int> microseconds = GeneratedColumn<int>(
    'microseconds',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [readingId, position, microseconds];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'rr_intervals';
  @override
  VerificationContext validateIntegrity(
    Insertable<RrIntervalRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('reading_id')) {
      context.handle(
        _readingIdMeta,
        readingId.isAcceptableOrUnknown(data['reading_id']!, _readingIdMeta),
      );
    } else if (isInserting) {
      context.missing(_readingIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('microseconds')) {
      context.handle(
        _microsecondsMeta,
        microseconds.isAcceptableOrUnknown(
          data['microseconds']!,
          _microsecondsMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_microsecondsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {readingId, position};
  @override
  RrIntervalRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RrIntervalRow(
      readingId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      microseconds: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}microseconds'],
      )!,
    );
  }

  @override
  $RrIntervalsTable createAlias(String alias) {
    return $RrIntervalsTable(attachedDatabase, alias);
  }
}

class RrIntervalRow extends DataClass implements Insertable<RrIntervalRow> {
  final int readingId;

  /// Its place among the reading's RR intervals, from 0.
  final int position;
  final int microseconds;
  const RrIntervalRow({
    required this.readingId,
    required this.position,
    required this.microseconds,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['reading_id'] = Variable<int>(readingId);
    map['position'] = Variable<int>(position);
    map['microseconds'] = Variable<int>(microseconds);
    return map;
  }

  RrIntervalsCompanion toCompanion(bool nullToAbsent) {
    return RrIntervalsCompanion(
      readingId: Value(readingId),
      position: Value(position),
      microseconds: Value(microseconds),
    );
  }

  factory RrIntervalRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RrIntervalRow(
      readingId: serializer.fromJson<int>(json['readingId']),
      position: serializer.fromJson<int>(json['position']),
      microseconds: serializer.fromJson<int>(json['microseconds']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'readingId': serializer.toJson<int>(readingId),
      'position': serializer.toJson<int>(position),
      'microseconds': serializer.toJson<int>(microseconds),
    };
  }

  RrIntervalRow copyWith({int? readingId, int? position, int? microseconds}) =>
      RrIntervalRow(
        readingId: readingId ?? this.readingId,
        position: position ?? this.position,
        microseconds: microseconds ?? this.microseconds,
      );
  RrIntervalRow copyWithCompanion(RrIntervalsCompanion data) {
    return RrIntervalRow(
      readingId: data.readingId.present ? data.readingId.value : this.readingId,
      position: data.position.present ? data.position.value : this.position,
      microseconds: data.microseconds.present
          ? data.microseconds.value
          : this.microseconds,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RrIntervalRow(')
          ..write('readingId: $readingId, ')
          ..write('position: $position, ')
          ..write('microseconds: $microseconds')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(readingId, position, microseconds);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RrIntervalRow &&
          other.readingId == this.readingId &&
          other.position == this.position &&
          other.microseconds == this.microseconds);
}

class RrIntervalsCompanion extends UpdateCompanion<RrIntervalRow> {
  final Value<int> readingId;
  final Value<int> position;
  final Value<int> microseconds;
  final Value<int> rowid;
  const RrIntervalsCompanion({
    this.readingId = const Value.absent(),
    this.position = const Value.absent(),
    this.microseconds = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RrIntervalsCompanion.insert({
    required int readingId,
    required int position,
    required int microseconds,
    this.rowid = const Value.absent(),
  }) : readingId = Value(readingId),
       position = Value(position),
       microseconds = Value(microseconds);
  static Insertable<RrIntervalRow> custom({
    Expression<int>? readingId,
    Expression<int>? position,
    Expression<int>? microseconds,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (readingId != null) 'reading_id': readingId,
      if (position != null) 'position': position,
      if (microseconds != null) 'microseconds': microseconds,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RrIntervalsCompanion copyWith({
    Value<int>? readingId,
    Value<int>? position,
    Value<int>? microseconds,
    Value<int>? rowid,
  }) {
    return RrIntervalsCompanion(
      readingId: readingId ?? this.readingId,
      position: position ?? this.position,
      microseconds: microseconds ?? this.microseconds,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (readingId.present) {
      map['reading_id'] = Variable<int>(readingId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (microseconds.present) {
      map['microseconds'] = Variable<int>(microseconds.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RrIntervalsCompanion(')
          ..write('readingId: $readingId, ')
          ..write('position: $position, ')
          ..write('microseconds: $microseconds, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $ConnectionEventsTable extends ConnectionEvents
    with TableInfo<$ConnectionEventsTable, ConnectionEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ConnectionEventsTable(this.attachedDatabase, [this._alias]);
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
  static const VerificationMeta _occurredAtMeta = const VerificationMeta(
    'occurredAt',
  );
  @override
  late final GeneratedColumn<int> occurredAt = GeneratedColumn<int>(
    'occurred_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [id, occurredAt, kind];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'connection_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<ConnectionEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('occurred_at')) {
      context.handle(
        _occurredAtMeta,
        occurredAt.isAcceptableOrUnknown(data['occurred_at']!, _occurredAtMeta),
      );
    } else if (isInserting) {
      context.missing(_occurredAtMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  ConnectionEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return ConnectionEventRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      occurredAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}occurred_at'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
    );
  }

  @override
  $ConnectionEventsTable createAlias(String alias) {
    return $ConnectionEventsTable(attachedDatabase, alias);
  }
}

class ConnectionEventRow extends DataClass
    implements Insertable<ConnectionEventRow> {
  final int id;

  /// When it happened, in microseconds since the epoch, UTC.
  final int occurredAt;

  /// A ConnectionEventKind's name.
  final String kind;
  const ConnectionEventRow({
    required this.id,
    required this.occurredAt,
    required this.kind,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['occurred_at'] = Variable<int>(occurredAt);
    map['kind'] = Variable<String>(kind);
    return map;
  }

  ConnectionEventsCompanion toCompanion(bool nullToAbsent) {
    return ConnectionEventsCompanion(
      id: Value(id),
      occurredAt: Value(occurredAt),
      kind: Value(kind),
    );
  }

  factory ConnectionEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return ConnectionEventRow(
      id: serializer.fromJson<int>(json['id']),
      occurredAt: serializer.fromJson<int>(json['occurredAt']),
      kind: serializer.fromJson<String>(json['kind']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'occurredAt': serializer.toJson<int>(occurredAt),
      'kind': serializer.toJson<String>(kind),
    };
  }

  ConnectionEventRow copyWith({int? id, int? occurredAt, String? kind}) =>
      ConnectionEventRow(
        id: id ?? this.id,
        occurredAt: occurredAt ?? this.occurredAt,
        kind: kind ?? this.kind,
      );
  ConnectionEventRow copyWithCompanion(ConnectionEventsCompanion data) {
    return ConnectionEventRow(
      id: data.id.present ? data.id.value : this.id,
      occurredAt: data.occurredAt.present
          ? data.occurredAt.value
          : this.occurredAt,
      kind: data.kind.present ? data.kind.value : this.kind,
    );
  }

  @override
  String toString() {
    return (StringBuffer('ConnectionEventRow(')
          ..write('id: $id, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('kind: $kind')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, occurredAt, kind);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ConnectionEventRow &&
          other.id == this.id &&
          other.occurredAt == this.occurredAt &&
          other.kind == this.kind);
}

class ConnectionEventsCompanion extends UpdateCompanion<ConnectionEventRow> {
  final Value<int> id;
  final Value<int> occurredAt;
  final Value<String> kind;
  const ConnectionEventsCompanion({
    this.id = const Value.absent(),
    this.occurredAt = const Value.absent(),
    this.kind = const Value.absent(),
  });
  ConnectionEventsCompanion.insert({
    this.id = const Value.absent(),
    required int occurredAt,
    required String kind,
  }) : occurredAt = Value(occurredAt),
       kind = Value(kind);
  static Insertable<ConnectionEventRow> custom({
    Expression<int>? id,
    Expression<int>? occurredAt,
    Expression<String>? kind,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (occurredAt != null) 'occurred_at': occurredAt,
      if (kind != null) 'kind': kind,
    });
  }

  ConnectionEventsCompanion copyWith({
    Value<int>? id,
    Value<int>? occurredAt,
    Value<String>? kind,
  }) {
    return ConnectionEventsCompanion(
      id: id ?? this.id,
      occurredAt: occurredAt ?? this.occurredAt,
      kind: kind ?? this.kind,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (occurredAt.present) {
      map['occurred_at'] = Variable<int>(occurredAt.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ConnectionEventsCompanion(')
          ..write('id: $id, ')
          ..write('occurredAt: $occurredAt, ')
          ..write('kind: $kind')
          ..write(')'))
        .toString();
  }
}

class $DemoReadingsTable extends DemoReadings
    with TableInfo<$DemoReadingsTable, DemoReadingRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DemoReadingsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _readingIdMeta = const VerificationMeta(
    'readingId',
  );
  @override
  late final GeneratedColumn<int> readingId = GeneratedColumn<int>(
    'reading_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES readings (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [readingId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'demo_readings';
  @override
  VerificationContext validateIntegrity(
    Insertable<DemoReadingRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('reading_id')) {
      context.handle(
        _readingIdMeta,
        readingId.isAcceptableOrUnknown(data['reading_id']!, _readingIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {readingId};
  @override
  DemoReadingRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DemoReadingRow(
      readingId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reading_id'],
      )!,
    );
  }

  @override
  $DemoReadingsTable createAlias(String alias) {
    return $DemoReadingsTable(attachedDatabase, alias);
  }
}

class DemoReadingRow extends DataClass implements Insertable<DemoReadingRow> {
  final int readingId;
  const DemoReadingRow({required this.readingId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['reading_id'] = Variable<int>(readingId);
    return map;
  }

  DemoReadingsCompanion toCompanion(bool nullToAbsent) {
    return DemoReadingsCompanion(readingId: Value(readingId));
  }

  factory DemoReadingRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DemoReadingRow(
      readingId: serializer.fromJson<int>(json['readingId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'readingId': serializer.toJson<int>(readingId)};
  }

  DemoReadingRow copyWith({int? readingId}) =>
      DemoReadingRow(readingId: readingId ?? this.readingId);
  DemoReadingRow copyWithCompanion(DemoReadingsCompanion data) {
    return DemoReadingRow(
      readingId: data.readingId.present ? data.readingId.value : this.readingId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DemoReadingRow(')
          ..write('readingId: $readingId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => readingId.hashCode;
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DemoReadingRow && other.readingId == this.readingId);
}

class DemoReadingsCompanion extends UpdateCompanion<DemoReadingRow> {
  final Value<int> readingId;
  const DemoReadingsCompanion({this.readingId = const Value.absent()});
  DemoReadingsCompanion.insert({this.readingId = const Value.absent()});
  static Insertable<DemoReadingRow> custom({Expression<int>? readingId}) {
    return RawValuesInsertable({
      if (readingId != null) 'reading_id': readingId,
    });
  }

  DemoReadingsCompanion copyWith({Value<int>? readingId}) {
    return DemoReadingsCompanion(readingId: readingId ?? this.readingId);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (readingId.present) {
      map['reading_id'] = Variable<int>(readingId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DemoReadingsCompanion(')
          ..write('readingId: $readingId')
          ..write(')'))
        .toString();
  }
}

class $DemoConnectionEventsTable extends DemoConnectionEvents
    with TableInfo<$DemoConnectionEventsTable, DemoConnectionEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DemoConnectionEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _eventIdMeta = const VerificationMeta(
    'eventId',
  );
  @override
  late final GeneratedColumn<int> eventId = GeneratedColumn<int>(
    'event_id',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES connection_events (id) ON DELETE CASCADE',
    ),
  );
  @override
  List<GeneratedColumn> get $columns => [eventId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'demo_connection_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<DemoConnectionEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('event_id')) {
      context.handle(
        _eventIdMeta,
        eventId.isAcceptableOrUnknown(data['event_id']!, _eventIdMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {eventId};
  @override
  DemoConnectionEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DemoConnectionEventRow(
      eventId: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}event_id'],
      )!,
    );
  }

  @override
  $DemoConnectionEventsTable createAlias(String alias) {
    return $DemoConnectionEventsTable(attachedDatabase, alias);
  }
}

class DemoConnectionEventRow extends DataClass
    implements Insertable<DemoConnectionEventRow> {
  final int eventId;
  const DemoConnectionEventRow({required this.eventId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['event_id'] = Variable<int>(eventId);
    return map;
  }

  DemoConnectionEventsCompanion toCompanion(bool nullToAbsent) {
    return DemoConnectionEventsCompanion(eventId: Value(eventId));
  }

  factory DemoConnectionEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DemoConnectionEventRow(
      eventId: serializer.fromJson<int>(json['eventId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{'eventId': serializer.toJson<int>(eventId)};
  }

  DemoConnectionEventRow copyWith({int? eventId}) =>
      DemoConnectionEventRow(eventId: eventId ?? this.eventId);
  DemoConnectionEventRow copyWithCompanion(DemoConnectionEventsCompanion data) {
    return DemoConnectionEventRow(
      eventId: data.eventId.present ? data.eventId.value : this.eventId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DemoConnectionEventRow(')
          ..write('eventId: $eventId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => eventId.hashCode;
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DemoConnectionEventRow && other.eventId == this.eventId);
}

class DemoConnectionEventsCompanion
    extends UpdateCompanion<DemoConnectionEventRow> {
  final Value<int> eventId;
  const DemoConnectionEventsCompanion({this.eventId = const Value.absent()});
  DemoConnectionEventsCompanion.insert({this.eventId = const Value.absent()});
  static Insertable<DemoConnectionEventRow> custom({Expression<int>? eventId}) {
    return RawValuesInsertable({if (eventId != null) 'event_id': eventId});
  }

  DemoConnectionEventsCompanion copyWith({Value<int>? eventId}) {
    return DemoConnectionEventsCompanion(eventId: eventId ?? this.eventId);
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (eventId.present) {
      map['event_id'] = Variable<int>(eventId.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DemoConnectionEventsCompanion(')
          ..write('eventId: $eventId')
          ..write(')'))
        .toString();
  }
}

abstract class _$PulseLinkDatabase extends GeneratedDatabase {
  _$PulseLinkDatabase(QueryExecutor e) : super(e);
  $PulseLinkDatabaseManager get managers => $PulseLinkDatabaseManager(this);
  late final $ReadingsTable readings = $ReadingsTable(this);
  late final $RrIntervalsTable rrIntervals = $RrIntervalsTable(this);
  late final $ConnectionEventsTable connectionEvents = $ConnectionEventsTable(
    this,
  );
  late final $DemoReadingsTable demoReadings = $DemoReadingsTable(this);
  late final $DemoConnectionEventsTable demoConnectionEvents =
      $DemoConnectionEventsTable(this);
  late final Index readingsMeasuredAt = Index(
    'readings_measured_at',
    'CREATE INDEX readings_measured_at ON readings (measured_at)',
  );
  late final Index connectionEventsOccurredAt = Index(
    'connection_events_occurred_at',
    'CREATE INDEX connection_events_occurred_at ON connection_events (occurred_at)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    readings,
    rrIntervals,
    connectionEvents,
    demoReadings,
    demoConnectionEvents,
    readingsMeasuredAt,
    connectionEventsOccurredAt,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'readings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('rr_intervals', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'readings',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('demo_readings', kind: UpdateKind.delete)],
    ),
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'connection_events',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('demo_connection_events', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$ReadingsTableCreateCompanionBuilder = ReadingsCompanion Function({
  Value<int> id,
  required int measuredAt,
  Value<int?> beatsPerMinute,
  Value<String?> skinContact,
  Value<String?> unavailableReason,
});
typedef $$ReadingsTableUpdateCompanionBuilder = ReadingsCompanion Function({
  Value<int> id,
  Value<int> measuredAt,
  Value<int?> beatsPerMinute,
  Value<String?> skinContact,
  Value<String?> unavailableReason,
});

final class $$ReadingsTableReferences
    extends BaseReferences<_$PulseLinkDatabase, $ReadingsTable, ReadingRow> {
  $$ReadingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$RrIntervalsTable, List<RrIntervalRow>>
  _rrIntervalsRefsTable(_$PulseLinkDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.rrIntervals,
        aliasName: 'readings__id__rr_intervals__reading_id',
      );

  $$RrIntervalsTableProcessedTableManager get rrIntervalsRefs {
    final manager = $$RrIntervalsTableTableManager(
      $_db,
      $_db.rrIntervals,
    ).filter((f) => f.readingId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_rrIntervalsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }

  static MultiTypedResultKey<$DemoReadingsTable, List<DemoReadingRow>>
  _demoReadingsRefsTable(_$PulseLinkDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.demoReadings,
        aliasName: 'readings__id__demo_readings__reading_id',
      );

  $$DemoReadingsTableProcessedTableManager get demoReadingsRefs {
    final manager = $$DemoReadingsTableTableManager(
      $_db,
      $_db.demoReadings,
    ).filter((f) => f.readingId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_demoReadingsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ReadingsTableFilterComposer
    extends Composer<_$PulseLinkDatabase, $ReadingsTable> {
  $$ReadingsTableFilterComposer({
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

  ColumnFilters<int> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get beatsPerMinute => $composableBuilder(
    column: $table.beatsPerMinute,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get skinContact => $composableBuilder(
    column: $table.skinContact,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unavailableReason => $composableBuilder(
    column: $table.unavailableReason,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> rrIntervalsRefs(
    Expression<bool> Function($$RrIntervalsTableFilterComposer f) f,
  ) {
    final $$RrIntervalsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.rrIntervals,
      getReferencedColumn: (t) => t.readingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RrIntervalsTableFilterComposer(
            $db: $db,
            $table: $db.rrIntervals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<bool> demoReadingsRefs(
    Expression<bool> Function($$DemoReadingsTableFilterComposer f) f,
  ) {
    final $$DemoReadingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.demoReadings,
      getReferencedColumn: (t) => t.readingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DemoReadingsTableFilterComposer(
            $db: $db,
            $table: $db.demoReadings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReadingsTableOrderingComposer
    extends Composer<_$PulseLinkDatabase, $ReadingsTable> {
  $$ReadingsTableOrderingComposer({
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

  ColumnOrderings<int> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get beatsPerMinute => $composableBuilder(
    column: $table.beatsPerMinute,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get skinContact => $composableBuilder(
    column: $table.skinContact,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unavailableReason => $composableBuilder(
    column: $table.unavailableReason,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ReadingsTableAnnotationComposer
    extends Composer<_$PulseLinkDatabase, $ReadingsTable> {
  $$ReadingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get measuredAt => $composableBuilder(
    column: $table.measuredAt,
    builder: (column) => column,
  );

  GeneratedColumn<int> get beatsPerMinute => $composableBuilder(
    column: $table.beatsPerMinute,
    builder: (column) => column,
  );

  GeneratedColumn<String> get skinContact => $composableBuilder(
    column: $table.skinContact,
    builder: (column) => column,
  );

  GeneratedColumn<String> get unavailableReason => $composableBuilder(
    column: $table.unavailableReason,
    builder: (column) => column,
  );

  Expression<T> rrIntervalsRefs<T extends Object>(
    Expression<T> Function($$RrIntervalsTableAnnotationComposer a) f,
  ) {
    final $$RrIntervalsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.rrIntervals,
      getReferencedColumn: (t) => t.readingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$RrIntervalsTableAnnotationComposer(
            $db: $db,
            $table: $db.rrIntervals,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }

  Expression<T> demoReadingsRefs<T extends Object>(
    Expression<T> Function($$DemoReadingsTableAnnotationComposer a) f,
  ) {
    final $$DemoReadingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.demoReadings,
      getReferencedColumn: (t) => t.readingId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DemoReadingsTableAnnotationComposer(
            $db: $db,
            $table: $db.demoReadings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ReadingsTableTableManager
    extends
        RootTableManager<
          _$PulseLinkDatabase,
          $ReadingsTable,
          ReadingRow,
          $$ReadingsTableFilterComposer,
          $$ReadingsTableOrderingComposer,
          $$ReadingsTableAnnotationComposer,
          $$ReadingsTableCreateCompanionBuilder,
          $$ReadingsTableUpdateCompanionBuilder,
          (ReadingRow, $$ReadingsTableReferences),
          ReadingRow,
          PrefetchHooks Function({bool rrIntervalsRefs, bool demoReadingsRefs})
        > {
  $$ReadingsTableTableManager(_$PulseLinkDatabase db, $ReadingsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ReadingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ReadingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ReadingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> measuredAt = const Value.absent(),
                Value<int?> beatsPerMinute = const Value.absent(),
                Value<String?> skinContact = const Value.absent(),
                Value<String?> unavailableReason = const Value.absent(),
              }) => ReadingsCompanion(
                id: id,
                measuredAt: measuredAt,
                beatsPerMinute: beatsPerMinute,
                skinContact: skinContact,
                unavailableReason: unavailableReason,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int measuredAt,
                Value<int?> beatsPerMinute = const Value.absent(),
                Value<String?> skinContact = const Value.absent(),
                Value<String?> unavailableReason = const Value.absent(),
              }) => ReadingsCompanion.insert(
                id: id,
                measuredAt: measuredAt,
                beatsPerMinute: beatsPerMinute,
                skinContact: skinContact,
                unavailableReason: unavailableReason,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ReadingsTable, ReadingRow>(table),
                  $$ReadingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback:
              ({rrIntervalsRefs = false, demoReadingsRefs = false}) {
                return PrefetchHooks(
                  db: db,
                  explicitlyWatchedTables: [
                    if (rrIntervalsRefs) db.rrIntervals,
                    if (demoReadingsRefs) db.demoReadings,
                  ],
                  addJoins: null,
                  getPrefetchedDataCallback: (items) async {
                    return [
                      if (rrIntervalsRefs)
                        await $_getPrefetchedDataByColumns<
                          ReadingRow,
                          $ReadingsTable,
                          RrIntervalRow,
                          $RrIntervalsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ReadingsTableReferences
                              ._rrIntervalsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReadingsTableReferences(
                                db,
                                table,
                                p0,
                              ).rrIntervalsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'reading_id',
                          typedResults: items,
                        ),
                      if (demoReadingsRefs)
                        await $_getPrefetchedDataByColumns<
                          ReadingRow,
                          $ReadingsTable,
                          DemoReadingRow,
                          $DemoReadingsTable
                        >(
                          currentTable: table,
                          referencedTable: $$ReadingsTableReferences
                              ._demoReadingsRefsTable(db),
                          managerFromTypedResult: (p0) =>
                              $$ReadingsTableReferences(
                                db,
                                table,
                                p0,
                              ).demoReadingsRefs,
                          currentColumn: 'id',
                          referencedColumn: 'reading_id',
                          typedResults: items,
                        ),
                    ];
                  },
                );
              },
        ),
      );
}

typedef $$ReadingsTableProcessedTableManager =
    ProcessedTableManager<
      _$PulseLinkDatabase,
      $ReadingsTable,
      ReadingRow,
      $$ReadingsTableFilterComposer,
      $$ReadingsTableOrderingComposer,
      $$ReadingsTableAnnotationComposer,
      $$ReadingsTableCreateCompanionBuilder,
      $$ReadingsTableUpdateCompanionBuilder,
      (ReadingRow, $$ReadingsTableReferences),
      ReadingRow,
      PrefetchHooks Function({bool rrIntervalsRefs, bool demoReadingsRefs})
    >;
typedef $$RrIntervalsTableCreateCompanionBuilder =
    RrIntervalsCompanion Function({
      required int readingId,
      required int position,
      required int microseconds,
      Value<int> rowid,
    });
typedef $$RrIntervalsTableUpdateCompanionBuilder =
    RrIntervalsCompanion Function({
      Value<int> readingId,
      Value<int> position,
      Value<int> microseconds,
      Value<int> rowid,
    });

final class $$RrIntervalsTableReferences
    extends
        BaseReferences<_$PulseLinkDatabase, $RrIntervalsTable, RrIntervalRow> {
  $$RrIntervalsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ReadingsTable _readingIdTable(_$PulseLinkDatabase db) =>
      db.readings.createAlias('rr_intervals__reading_id__readings__id');

  $$ReadingsTableProcessedTableManager get readingId {
    final $_column = $_itemColumn<int>('reading_id')!;

    final manager = $$ReadingsTableTableManager(
      $_db,
      $_db.readings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_readingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$RrIntervalsTableFilterComposer
    extends Composer<_$PulseLinkDatabase, $RrIntervalsTable> {
  $$RrIntervalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get microseconds => $composableBuilder(
    column: $table.microseconds,
    builder: (column) => ColumnFilters(column),
  );

  $$ReadingsTableFilterComposer get readingId {
    final $$ReadingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readingId,
      referencedTable: $db.readings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingsTableFilterComposer(
            $db: $db,
            $table: $db.readings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RrIntervalsTableOrderingComposer
    extends Composer<_$PulseLinkDatabase, $RrIntervalsTable> {
  $$RrIntervalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get microseconds => $composableBuilder(
    column: $table.microseconds,
    builder: (column) => ColumnOrderings(column),
  );

  $$ReadingsTableOrderingComposer get readingId {
    final $$ReadingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readingId,
      referencedTable: $db.readings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingsTableOrderingComposer(
            $db: $db,
            $table: $db.readings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RrIntervalsTableAnnotationComposer
    extends Composer<_$PulseLinkDatabase, $RrIntervalsTable> {
  $$RrIntervalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<int> get microseconds => $composableBuilder(
    column: $table.microseconds,
    builder: (column) => column,
  );

  $$ReadingsTableAnnotationComposer get readingId {
    final $$ReadingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readingId,
      referencedTable: $db.readings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingsTableAnnotationComposer(
            $db: $db,
            $table: $db.readings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$RrIntervalsTableTableManager
    extends
        RootTableManager<
          _$PulseLinkDatabase,
          $RrIntervalsTable,
          RrIntervalRow,
          $$RrIntervalsTableFilterComposer,
          $$RrIntervalsTableOrderingComposer,
          $$RrIntervalsTableAnnotationComposer,
          $$RrIntervalsTableCreateCompanionBuilder,
          $$RrIntervalsTableUpdateCompanionBuilder,
          (RrIntervalRow, $$RrIntervalsTableReferences),
          RrIntervalRow,
          PrefetchHooks Function({bool readingId})
        > {
  $$RrIntervalsTableTableManager(
    _$PulseLinkDatabase db,
    $RrIntervalsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RrIntervalsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RrIntervalsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RrIntervalsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> readingId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> microseconds = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RrIntervalsCompanion(
                readingId: readingId,
                position: position,
                microseconds: microseconds,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required int readingId,
                required int position,
                required int microseconds,
                Value<int> rowid = const Value.absent(),
              }) => RrIntervalsCompanion.insert(
                readingId: readingId,
                position: position,
                microseconds: microseconds,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RrIntervalsTable, RrIntervalRow>(table),
                  $$RrIntervalsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({readingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (readingId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.readingId,
                        referencedTable: $$RrIntervalsTableReferences
                            ._readingIdTable(db),
                        referencedColumn: $$RrIntervalsTableReferences
                            ._readingIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$RrIntervalsTableProcessedTableManager =
    ProcessedTableManager<
      _$PulseLinkDatabase,
      $RrIntervalsTable,
      RrIntervalRow,
      $$RrIntervalsTableFilterComposer,
      $$RrIntervalsTableOrderingComposer,
      $$RrIntervalsTableAnnotationComposer,
      $$RrIntervalsTableCreateCompanionBuilder,
      $$RrIntervalsTableUpdateCompanionBuilder,
      (RrIntervalRow, $$RrIntervalsTableReferences),
      RrIntervalRow,
      PrefetchHooks Function({bool readingId})
    >;
typedef $$ConnectionEventsTableCreateCompanionBuilder =
    ConnectionEventsCompanion Function({
      Value<int> id,
      required int occurredAt,
      required String kind,
    });
typedef $$ConnectionEventsTableUpdateCompanionBuilder =
    ConnectionEventsCompanion Function({
      Value<int> id,
      Value<int> occurredAt,
      Value<String> kind,
    });

final class $$ConnectionEventsTableReferences
    extends
        BaseReferences<
          _$PulseLinkDatabase,
          $ConnectionEventsTable,
          ConnectionEventRow
        > {
  $$ConnectionEventsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static MultiTypedResultKey<
    $DemoConnectionEventsTable,
    List<DemoConnectionEventRow>
  >
  _demoConnectionEventsRefsTable(_$PulseLinkDatabase db) =>
      MultiTypedResultKey.fromTable(
        db.demoConnectionEvents,
        aliasName: 'connection_events__id__demo_connection_events__event_id',
      );

  $$DemoConnectionEventsTableProcessedTableManager
  get demoConnectionEventsRefs {
    final manager = $$DemoConnectionEventsTableTableManager(
      $_db,
      $_db.demoConnectionEvents,
    ).filter((f) => f.eventId.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(
      _demoConnectionEventsRefsTable($_db),
    );
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$ConnectionEventsTableFilterComposer
    extends Composer<_$PulseLinkDatabase, $ConnectionEventsTable> {
  $$ConnectionEventsTableFilterComposer({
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

  ColumnFilters<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> demoConnectionEventsRefs(
    Expression<bool> Function($$DemoConnectionEventsTableFilterComposer f) f,
  ) {
    final $$DemoConnectionEventsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.demoConnectionEvents,
      getReferencedColumn: (t) => t.eventId,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$DemoConnectionEventsTableFilterComposer(
            $db: $db,
            $table: $db.demoConnectionEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$ConnectionEventsTableOrderingComposer
    extends Composer<_$PulseLinkDatabase, $ConnectionEventsTable> {
  $$ConnectionEventsTableOrderingComposer({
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

  ColumnOrderings<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ConnectionEventsTableAnnotationComposer
    extends Composer<_$PulseLinkDatabase, $ConnectionEventsTable> {
  $$ConnectionEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<int> get occurredAt => $composableBuilder(
    column: $table.occurredAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  Expression<T> demoConnectionEventsRefs<T extends Object>(
    Expression<T> Function($$DemoConnectionEventsTableAnnotationComposer a) f,
  ) {
    final $$DemoConnectionEventsTableAnnotationComposer composer =
        $composerBuilder(
          composer: this,
          getCurrentColumn: (t) => t.id,
          referencedTable: $db.demoConnectionEvents,
          getReferencedColumn: (t) => t.eventId,
          builder:
              (
                joinBuilder, {
                $addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer,
              }) => $$DemoConnectionEventsTableAnnotationComposer(
                $db: $db,
                $table: $db.demoConnectionEvents,
                $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                joinBuilder: joinBuilder,
                $removeJoinBuilderFromRootComposer:
                    $removeJoinBuilderFromRootComposer,
              ),
        );
    return f(composer);
  }
}

class $$ConnectionEventsTableTableManager
    extends
        RootTableManager<
          _$PulseLinkDatabase,
          $ConnectionEventsTable,
          ConnectionEventRow,
          $$ConnectionEventsTableFilterComposer,
          $$ConnectionEventsTableOrderingComposer,
          $$ConnectionEventsTableAnnotationComposer,
          $$ConnectionEventsTableCreateCompanionBuilder,
          $$ConnectionEventsTableUpdateCompanionBuilder,
          (ConnectionEventRow, $$ConnectionEventsTableReferences),
          ConnectionEventRow,
          PrefetchHooks Function({bool demoConnectionEventsRefs})
        > {
  $$ConnectionEventsTableTableManager(
    _$PulseLinkDatabase db,
    $ConnectionEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ConnectionEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ConnectionEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ConnectionEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<int> occurredAt = const Value.absent(),
                Value<String> kind = const Value.absent(),
              }) => ConnectionEventsCompanion(
                id: id,
                occurredAt: occurredAt,
                kind: kind,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required int occurredAt,
                required String kind,
              }) => ConnectionEventsCompanion.insert(
                id: id,
                occurredAt: occurredAt,
                kind: kind,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ConnectionEventsTable, ConnectionEventRow>(
                    table,
                  ),
                  $$ConnectionEventsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({demoConnectionEventsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (demoConnectionEventsRefs) db.demoConnectionEvents,
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (demoConnectionEventsRefs)
                    await $_getPrefetchedDataByColumns<
                      ConnectionEventRow,
                      $ConnectionEventsTable,
                      DemoConnectionEventRow,
                      $DemoConnectionEventsTable
                    >(
                      currentTable: table,
                      referencedTable: $$ConnectionEventsTableReferences
                          ._demoConnectionEventsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$ConnectionEventsTableReferences(
                            db,
                            table,
                            p0,
                          ).demoConnectionEventsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'event_id',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$ConnectionEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$PulseLinkDatabase,
      $ConnectionEventsTable,
      ConnectionEventRow,
      $$ConnectionEventsTableFilterComposer,
      $$ConnectionEventsTableOrderingComposer,
      $$ConnectionEventsTableAnnotationComposer,
      $$ConnectionEventsTableCreateCompanionBuilder,
      $$ConnectionEventsTableUpdateCompanionBuilder,
      (ConnectionEventRow, $$ConnectionEventsTableReferences),
      ConnectionEventRow,
      PrefetchHooks Function({bool demoConnectionEventsRefs})
    >;
typedef $$DemoReadingsTableCreateCompanionBuilder =
    DemoReadingsCompanion Function({Value<int> readingId});
typedef $$DemoReadingsTableUpdateCompanionBuilder =
    DemoReadingsCompanion Function({Value<int> readingId});

final class $$DemoReadingsTableReferences
    extends
        BaseReferences<
          _$PulseLinkDatabase,
          $DemoReadingsTable,
          DemoReadingRow
        > {
  $$DemoReadingsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $ReadingsTable _readingIdTable(_$PulseLinkDatabase db) =>
      db.readings.createAlias('demo_readings__reading_id__readings__id');

  $$ReadingsTableProcessedTableManager get readingId {
    final $_column = $_itemColumn<int>('reading_id')!;

    final manager = $$ReadingsTableTableManager(
      $_db,
      $_db.readings,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_readingIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DemoReadingsTableFilterComposer
    extends Composer<_$PulseLinkDatabase, $DemoReadingsTable> {
  $$DemoReadingsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$ReadingsTableFilterComposer get readingId {
    final $$ReadingsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readingId,
      referencedTable: $db.readings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingsTableFilterComposer(
            $db: $db,
            $table: $db.readings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DemoReadingsTableOrderingComposer
    extends Composer<_$PulseLinkDatabase, $DemoReadingsTable> {
  $$DemoReadingsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$ReadingsTableOrderingComposer get readingId {
    final $$ReadingsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readingId,
      referencedTable: $db.readings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingsTableOrderingComposer(
            $db: $db,
            $table: $db.readings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DemoReadingsTableAnnotationComposer
    extends Composer<_$PulseLinkDatabase, $DemoReadingsTable> {
  $$DemoReadingsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$ReadingsTableAnnotationComposer get readingId {
    final $$ReadingsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.readingId,
      referencedTable: $db.readings,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ReadingsTableAnnotationComposer(
            $db: $db,
            $table: $db.readings,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DemoReadingsTableTableManager
    extends
        RootTableManager<
          _$PulseLinkDatabase,
          $DemoReadingsTable,
          DemoReadingRow,
          $$DemoReadingsTableFilterComposer,
          $$DemoReadingsTableOrderingComposer,
          $$DemoReadingsTableAnnotationComposer,
          $$DemoReadingsTableCreateCompanionBuilder,
          $$DemoReadingsTableUpdateCompanionBuilder,
          (DemoReadingRow, $$DemoReadingsTableReferences),
          DemoReadingRow,
          PrefetchHooks Function({bool readingId})
        > {
  $$DemoReadingsTableTableManager(
    _$PulseLinkDatabase db,
    $DemoReadingsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DemoReadingsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DemoReadingsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DemoReadingsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> readingId = const Value.absent(),
          }) => DemoReadingsCompanion(readingId: readingId),
          createCompanionCallback: ({
            Value<int> readingId = const Value.absent(),
          }) => DemoReadingsCompanion.insert(readingId: readingId),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DemoReadingsTable, DemoReadingRow>(table),
                  $$DemoReadingsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({readingId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (readingId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.readingId,
                        referencedTable: $$DemoReadingsTableReferences
                            ._readingIdTable(db),
                        referencedColumn: $$DemoReadingsTableReferences
                            ._readingIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DemoReadingsTableProcessedTableManager =
    ProcessedTableManager<
      _$PulseLinkDatabase,
      $DemoReadingsTable,
      DemoReadingRow,
      $$DemoReadingsTableFilterComposer,
      $$DemoReadingsTableOrderingComposer,
      $$DemoReadingsTableAnnotationComposer,
      $$DemoReadingsTableCreateCompanionBuilder,
      $$DemoReadingsTableUpdateCompanionBuilder,
      (DemoReadingRow, $$DemoReadingsTableReferences),
      DemoReadingRow,
      PrefetchHooks Function({bool readingId})
    >;
typedef $$DemoConnectionEventsTableCreateCompanionBuilder =
    DemoConnectionEventsCompanion Function({Value<int> eventId});
typedef $$DemoConnectionEventsTableUpdateCompanionBuilder =
    DemoConnectionEventsCompanion Function({Value<int> eventId});

final class $$DemoConnectionEventsTableReferences
    extends
        BaseReferences<
          _$PulseLinkDatabase,
          $DemoConnectionEventsTable,
          DemoConnectionEventRow
        > {
  $$DemoConnectionEventsTableReferences(
    super.$_db,
    super.$_table,
    super.$_typedResult,
  );

  static $ConnectionEventsTable _eventIdTable(_$PulseLinkDatabase db) => db
      .connectionEvents
      .createAlias('demo_connection_events__event_id__connection_events__id');

  $$ConnectionEventsTableProcessedTableManager get eventId {
    final $_column = $_itemColumn<int>('event_id')!;

    final manager = $$ConnectionEventsTableTableManager(
      $_db,
      $_db.connectionEvents,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_eventIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$DemoConnectionEventsTableFilterComposer
    extends Composer<_$PulseLinkDatabase, $DemoConnectionEventsTable> {
  $$DemoConnectionEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$ConnectionEventsTableFilterComposer get eventId {
    final $$ConnectionEventsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.eventId,
      referencedTable: $db.connectionEvents,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConnectionEventsTableFilterComposer(
            $db: $db,
            $table: $db.connectionEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DemoConnectionEventsTableOrderingComposer
    extends Composer<_$PulseLinkDatabase, $DemoConnectionEventsTable> {
  $$DemoConnectionEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$ConnectionEventsTableOrderingComposer get eventId {
    final $$ConnectionEventsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.eventId,
      referencedTable: $db.connectionEvents,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConnectionEventsTableOrderingComposer(
            $db: $db,
            $table: $db.connectionEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DemoConnectionEventsTableAnnotationComposer
    extends Composer<_$PulseLinkDatabase, $DemoConnectionEventsTable> {
  $$DemoConnectionEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$ConnectionEventsTableAnnotationComposer get eventId {
    final $$ConnectionEventsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.eventId,
      referencedTable: $db.connectionEvents,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$ConnectionEventsTableAnnotationComposer(
            $db: $db,
            $table: $db.connectionEvents,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$DemoConnectionEventsTableTableManager
    extends
        RootTableManager<
          _$PulseLinkDatabase,
          $DemoConnectionEventsTable,
          DemoConnectionEventRow,
          $$DemoConnectionEventsTableFilterComposer,
          $$DemoConnectionEventsTableOrderingComposer,
          $$DemoConnectionEventsTableAnnotationComposer,
          $$DemoConnectionEventsTableCreateCompanionBuilder,
          $$DemoConnectionEventsTableUpdateCompanionBuilder,
          (DemoConnectionEventRow, $$DemoConnectionEventsTableReferences),
          DemoConnectionEventRow,
          PrefetchHooks Function({bool eventId})
        > {
  $$DemoConnectionEventsTableTableManager(
    _$PulseLinkDatabase db,
    $DemoConnectionEventsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DemoConnectionEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DemoConnectionEventsTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$DemoConnectionEventsTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback: ({
            Value<int> eventId = const Value.absent(),
          }) => DemoConnectionEventsCompanion(eventId: eventId),
          createCompanionCallback: ({
            Value<int> eventId = const Value.absent(),
          }) => DemoConnectionEventsCompanion.insert(eventId: eventId),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<
                    $DemoConnectionEventsTable,
                    DemoConnectionEventRow
                  >(table),
                  $$DemoConnectionEventsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({eventId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (eventId) {
                      state = state.withJoin(
                        currentTable: table,
                        currentColumn: table.eventId,
                        referencedTable: $$DemoConnectionEventsTableReferences
                            ._eventIdTable(db),
                        referencedColumn: $$DemoConnectionEventsTableReferences
                            ._eventIdTable(db)
                            .id,
                      ) as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$DemoConnectionEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$PulseLinkDatabase,
      $DemoConnectionEventsTable,
      DemoConnectionEventRow,
      $$DemoConnectionEventsTableFilterComposer,
      $$DemoConnectionEventsTableOrderingComposer,
      $$DemoConnectionEventsTableAnnotationComposer,
      $$DemoConnectionEventsTableCreateCompanionBuilder,
      $$DemoConnectionEventsTableUpdateCompanionBuilder,
      (DemoConnectionEventRow, $$DemoConnectionEventsTableReferences),
      DemoConnectionEventRow,
      PrefetchHooks Function({bool eventId})
    >;

class $PulseLinkDatabaseManager {
  final _$PulseLinkDatabase _db;
  $PulseLinkDatabaseManager(this._db);
  $$ReadingsTableTableManager get readings =>
      $$ReadingsTableTableManager(_db, _db.readings);
  $$RrIntervalsTableTableManager get rrIntervals =>
      $$RrIntervalsTableTableManager(_db, _db.rrIntervals);
  $$ConnectionEventsTableTableManager get connectionEvents =>
      $$ConnectionEventsTableTableManager(_db, _db.connectionEvents);
  $$DemoReadingsTableTableManager get demoReadings =>
      $$DemoReadingsTableTableManager(_db, _db.demoReadings);
  $$DemoConnectionEventsTableTableManager get demoConnectionEvents =>
      $$DemoConnectionEventsTableTableManager(_db, _db.demoConnectionEvents);
}
