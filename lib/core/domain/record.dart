import 'package:freezed_annotation/freezed_annotation.dart';
part 'record.freezed.dart';
part 'record.g.dart';

@freezed
abstract class SchoolRecord with _$SchoolRecord {
  const SchoolRecord._();
  const factory SchoolRecord({
    required String id,
    required String collection,
    @Default({}) Map<String, dynamic> data,
  }) = _SchoolRecord;
  factory SchoolRecord.fromJson(Map<String, dynamic> json) =>
      _$SchoolRecordFromJson(json);
  String text(String key) => data[key]?.toString() ?? '';
  num number(String key) => num.tryParse(text(key)) ?? 0;
  bool get archived => data['status'] == 'archived';
  String get title => text('name').isNotEmpty ? text('name') : text('title');
}
