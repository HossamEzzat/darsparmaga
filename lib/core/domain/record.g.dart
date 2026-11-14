// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'record.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_SchoolRecord _$SchoolRecordFromJson(Map<String, dynamic> json) =>
    _SchoolRecord(
      id: json['id'] as String,
      collection: json['collection'] as String,
      data: json['data'] as Map<String, dynamic>? ?? const {},
    );

Map<String, dynamic> _$SchoolRecordToJson(_SchoolRecord instance) =>
    <String, dynamic>{
      'id': instance.id,
      'collection': instance.collection,
      'data': instance.data,
    };
