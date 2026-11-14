// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'record.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$SchoolRecord {

 String get id; String get collection; Map<String, dynamic> get data;
/// Create a copy of SchoolRecord
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SchoolRecordCopyWith<SchoolRecord> get copyWith => _$SchoolRecordCopyWithImpl<SchoolRecord>(this as SchoolRecord, _$identity);

  /// Serializes this SchoolRecord to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SchoolRecord;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SchoolRecord&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.collection, _this.collection) || other.collection == _this.collection)&&const DeepCollectionEquality().equals(other.data, _this.data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SchoolRecord;
  return Object.hash(runtimeType,_this.id,_this.collection,const DeepCollectionEquality().hash(_this.data));
}

@override
String toString() {
  final _this = this as SchoolRecord;
  return 'SchoolRecord(id: ${_this.id}, collection: ${_this.collection}, data: ${_this.data})';
}


}

/// @nodoc
abstract mixin class $SchoolRecordCopyWith<$Res>  {
  factory $SchoolRecordCopyWith(SchoolRecord value, $Res Function(SchoolRecord) _then) = _$SchoolRecordCopyWithImpl;
@useResult
$Res call({
 String id, String collection, Map<String, dynamic> data
});




}
/// @nodoc
class _$SchoolRecordCopyWithImpl<$Res>
    implements $SchoolRecordCopyWith<$Res> {
  _$SchoolRecordCopyWithImpl(this._self, this._then);

  final SchoolRecord _self;
  final $Res Function(SchoolRecord) _then;

/// Create a copy of SchoolRecord
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? collection = null,Object? data = null,}) {
  return _then(SchoolRecord(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,collection: null == collection ? _self.collection : collection // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self.data : data // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}

}


/// Adds pattern-matching-related methods to [SchoolRecord].
extension SchoolRecordPatterns on SchoolRecord {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SchoolRecord value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SchoolRecord() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SchoolRecord value)  $default,){
final _that = this;
switch (_that) {
case _SchoolRecord():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SchoolRecord value)?  $default,){
final _that = this;
switch (_that) {
case _SchoolRecord() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String collection,  Map<String, dynamic> data)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SchoolRecord() when $default != null:
return $default(_that.id,_that.collection,_that.data);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String collection,  Map<String, dynamic> data)  $default,) {final _that = this;
switch (_that) {
case _SchoolRecord():
return $default(_that.id,_that.collection,_that.data);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String collection,  Map<String, dynamic> data)?  $default,) {final _that = this;
switch (_that) {
case _SchoolRecord() when $default != null:
return $default(_that.id,_that.collection,_that.data);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SchoolRecord extends SchoolRecord {
  const _SchoolRecord({required this.id, required this.collection,  Map<String, dynamic> data = const {}}): _data = data,super._();
  factory _SchoolRecord.fromJson(Map<String, dynamic> json) => _$SchoolRecordFromJson(json);

@override final  String id;
@override final  String collection;
 final  Map<String, dynamic> _data;
@override@JsonKey() Map<String, dynamic> get data {
  if (_data is EqualUnmodifiableMapView) return _data;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_data);
}


/// Create a copy of SchoolRecord
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SchoolRecordCopyWith<_SchoolRecord> get copyWith => __$SchoolRecordCopyWithImpl<_SchoolRecord>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SchoolRecordToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SchoolRecord&&(identical(other.id, id) || other.id == id)&&(identical(other.collection, collection) || other.collection == collection)&&const DeepCollectionEquality().equals(other.data, _data));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,collection,const DeepCollectionEquality().hash(_data));
}

@override
String toString() {
    return 'SchoolRecord(id: $id, collection: $collection, data: $data)';
}


}

/// @nodoc
abstract mixin class _$SchoolRecordCopyWith<$Res> implements $SchoolRecordCopyWith<$Res> {
  factory _$SchoolRecordCopyWith(_SchoolRecord value, $Res Function(_SchoolRecord) _then) = __$SchoolRecordCopyWithImpl;
@override @useResult
$Res call({
 String id, String collection, Map<String, dynamic> data
});




}
/// @nodoc
class __$SchoolRecordCopyWithImpl<$Res>
    implements _$SchoolRecordCopyWith<$Res> {
  __$SchoolRecordCopyWithImpl(this._self, this._then);

  final _SchoolRecord _self;
  final $Res Function(_SchoolRecord) _then;

/// Create a copy of SchoolRecord
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? collection = null,Object? data = null,}) {
  return _then(_SchoolRecord(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,collection: null == collection ? _self.collection : collection // ignore: cast_nullable_to_non_nullable
as String,data: null == data ? _self._data : data // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}


}

// dart format on
