import 'dart:convert';

import 'points_rules.dart';
import 'report_analytics.dart';
import 'achievement_rules.dart';

import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'package:crypto/crypto.dart';

class PageResult {
  const PageResult(this.rows, this.hasMore);
  final List<Map<String, dynamic>> rows;
  final bool hasMore;
}

/// On-device copy of the school rules used by Cloud Functions.
class SchoolEngine {
  final Map<String, Map<String, Map<String, dynamic>>> _db = {};
  int _sequence = 0;

  static const schemas = <String, List<String>>{
    'students': [
      'name',
      'code',
      'phone?',
      'guardianPhone?',
      'enrollmentDate',
      'notes?',
    ],
    'academicYears': ['name', 'startDate', 'endDate'],
    'terms': ['name', 'academicYearId', 'startDate', 'endDate'],
    'groups': ['name', 'academicYearId', 'schedule', 'description?'],
    'enrollments': ['studentId', 'academicYearId', 'groupId'],
    'sessions': [
      'title',
      'termId?',
      'academicYearId',
      'groupId',
      'date',
      'startTime',
      'endTime',
      'description?',
    ],
    'exams': [
      'title',
      'termId?',
      'academicYearId',
      'groupId',
      'date',
      'maxScore',
      'description?',
    ],
    'homework': [
      'title',
      'termId?',
      'academicYearId',
      'groupId',
      'dueDate',
      'maxScore',
      'description?',
    ],
    'badges': ['name', 'criteria', 'description?'],
    'rewards': ['name', 'cost', 'description?'],
  };

  static final backupCollections = [
    ...schemas.keys,
    'attendanceRecords',
    'examResults',
    'homeworkSubmissions',
    'pointTransactions',
    'pointBalances',
    'studentBadges',
    'rewardRedemptions',
    'activities',
    'notifications',
    'settings',
    'studentCodes',
    'reversals',
    'monthReports',
  ];

  static const _labels = {
    'saveRecord': 'حفظ سجل',
    'points': 'تعديل نقاط',
    'redeem': 'استبدال مكافأة',
    'academic': 'تسجيل حضور أو تقييم',
    'badge': 'منح شارة',
    'settings': 'تعديل الإعدادات',
    'activateYear': 'تغيير العام الحالي',
    'import': 'استيراد طلاب',
    'restore': 'استعادة نسخة احتياطية',
    'monthReport': 'رصد عدد الطلاب أول الشهر',
    'purgeLegacyCohort': 'مسح البيانات القديمة',
  };

  Map<String, dynamic>? read(String collection, String id) {
    final data = _db[collection]?[id];
    return data == null ? null : Map<String, dynamic>.from(data);
  }

  PageResult list(
    String collection, {
    String? year,
    String? group,
    String? student,
    String? afterId,
    int limit = 50,
  }) {
    final chronological = {
      'activities',
      'notifications',
      'pointTransactions',
      'rewardRedemptions',
      'studentBadges',
    }.contains(collection);
    final rows = _rows(collection).where((row) {
      if (year != null && year.isNotEmpty && row['academicYearId'] != year) {
        return false;
      }
      if (group != null && group.isNotEmpty && row['groupId'] != group) {
        return false;
      }
      if (student != null && row['studentId'] != student) return false;
      return true;
    }).toList();
    rows.sort((a, b) {
      if (chronological) {
        final byDate = '${b['createdAt']}'.compareTo('${a['createdAt']}');
        if (byDate != 0) return byDate;
      }
      return '${a['id']}'.compareTo('${b['id']}');
    });
    var start = 0;
    if (afterId != null) {
      final index = rows.indexWhere((row) => row['id'] == afterId);
      start = index < 0 ? rows.length : index + 1;
    }
    final page = rows.skip(start).take(limit + 1).toList();
    return PageResult(
      page.take(limit).map((row) => Map<String, dynamic>.from(row)).toList(),
      page.length > limit,
    );
  }

  Map<String, dynamic> dispatch(String action, Map<String, dynamic> data) {
    switch (action) {
      case 'prepareCohort':
        return prepareCohort();
      case 'purgeLegacyCohort':
        return purgeLegacyCohort();
      case 'captureMonthReport':
        return captureMonthReport(data);
      case 'startNewCohort':
        _require(
          data['confirmation'] == 'حذف الدفعة',
          'اكتب حذف الدفعة لتأكيد بدء دفعة جديدة',
        );
        _db.clear();
        return prepareCohort();
      case 'saveRecord':
        return saveRecord(
          data['collection'] as String?,
          data['id'] as String?,
          Map<String, dynamic>.from(data['data'] as Map? ?? {}),
        );
      case 'activateYear':
        return _activateYear('${data['id']}');
      case 'saveSettings':
        return _saveSettings(data);
      case 'saveAchievementRules':
        final rules = AchievementRules.validate(data['achievementRules']);
        for (final rule in rules) {
          _existing('badges', rule['badgeId'] as String);
        }
        _put('settings', 'general', {
          ...?read('settings', 'general'),
          'achievementRules': rules,
        });
        _audit('settings', {'achievementRules': rules});
        return {'ok': true};
      case 'evaluateAchievements':
        return _evaluateAchievements(data['year'] as String);
      case 'savePointsRules':
        final rules = PointsRules.validate(data['pointsRules']);
        _put('settings', 'general', {
          ...?read('settings', 'general'),
          'pointsRules': rules,
        });
        _audit('settings', {'pointsRules': rules});
        return {'ok': true};
      case 'saveAcademicRecords':
        return _saveAcademic(data);
      case 'adjustPoints':
        return _ledger(data, 'manual');
      case 'reversePoints':
        return _ledger(data, 'reverse');
      case 'redeemReward':
        return _ledger(data, 'redeem');
      case 'awardBadge':
        return _awardBadge(data);
      case 'importStudents':
        return _importStudents(data['rows']);
      case 'restoreBackup':
        return _restore(data);
      case 'markNotificationRead':
        return _markRead(data['id']);
      case 'refreshNotifications':
        return _refreshNotifications();
      default:
        throw StateError('هذه العملية غير متاحة.');
    }
  }

  /// Compatibility context only: the teacher manages one roster, not academic setup.
  Map<String, dynamic> prepareCohort() {
    final settings = read('settings', 'general') ?? {};
    var year = read('academicYears', '${settings['currentYearId']}');
    String? yearId = year != null && year['status'] != 'archived'
        ? settings['currentYearId'] as String?
        : null;
    yearId ??=
        _rows('academicYears')
                .where((r) => r['status'] != 'archived')
                .firstOrNull?['id']
            as String?;
    yearId ??=
        saveRecord('academicYears', null, {
              'name': 'دفعة الصف الثاني الثانوي',
              'startDate': '2000-01-01',
              'endDate': '2100-12-31',
            })['id']
            as String;
    var groupId = settings['currentGroupId'] as String?;
    final group = groupId == null ? null : read('groups', groupId);
    if (group == null ||
        group['academicYearId'] != yearId ||
        group['status'] == 'archived') {
      groupId =
          _rows('groups')
                  .where(
                    (g) =>
                        g['academicYearId'] == yearId &&
                        g['status'] != 'archived',
                  )
                  .firstOrNull?['id']
              as String?;
    }
    groupId ??=
        saveRecord('groups', null, {
              'name': 'مجموعتي • برمجة بكالوريا',
              'academicYearId': yearId,
              'schedule': 'مواعيد الحصص',
            })['id']
            as String;
    _put('settings', 'general', {
      ...settings,
      'currentYearId': yearId,
      'currentGroupId': groupId,
      'simpleCohort': true,
      'purgedGeneration': legacyPurgeGeneration,
    });
    for (final student in _rows(
      'students',
    ).where((s) => s['status'] != 'archived')) {
      final id = _hash([student['id'], yearId, groupId]);
      if (read('enrollments', id) == null) {
        saveRecord('enrollments', null, {
          'studentId': student['id'],
          'academicYearId': yearId,
          'groupId': groupId,
        });
      }
    }
    return {'year': yearId, 'group': groupId};
  }

  Map<String, dynamic> cohortDefaults(
    String collection,
    Map<String, dynamic> input,
  ) {
    final result = Map<String, dynamic>.from(input);
    final settings = read('settings', 'general') ?? {};
    if (settings['simpleCohort'] != true) return result;
    if (['sessions', 'exams', 'homework'].contains(collection)) {
      result['academicYearId'] ??= settings['currentYearId'];
      result['groupId'] ??= settings['currentGroupId'];
    }
    if (collection == 'students') {
      if ('${result['code'] ?? ''}'.trim().isEmpty) {
        var code = 1;
        final codes = _rows('students').map((s) => s['code']).toSet();
        while (codes.contains('S$code')) {
          code++;
        }
        result['code'] = 'S$code';
      }
      result['enrollmentDate'] ??= cairoToday();
    }
    return result;
  }

  Map<String, dynamic> saveRecord(
    String? collection,
    String? id,
    Map<String, dynamic> data,
  ) {
    final clean = _validate(collection, data);
    final targetId = collection == 'enrollments'
        ? _hash([clean['studentId'], clean['academicYearId'], clean['groupId']])
        : (id != null && id.isNotEmpty ? _identifier(id) : _newId());
    final previous = read(collection!, targetId);
    if (previous != null && data['updatedAt'] != previous['updatedAt']) {
      throw StateError('تم تعديل السجل من نافذة أخرى. حدّث البيانات أولًا.');
    }
    if (previous != null &&
        [
          'enrollments',
          'terms',
          'groups',
          'sessions',
          'exams',
          'homework',
        ].contains(collection)) {
      for (final key in ['academicYearId', 'groupId', 'studentId', 'termId']) {
        final old = previous[key];
        if (old != null && '$old'.isNotEmpty) {
          _require(
            old == clean[key],
            'لا يمكن نقل سجل تاريخي بين الأعوام أو المجموعات. أنشئ سجلًا جديدًا.',
          );
        }
      }
    }
    _references(clean);
    if (collection == 'terms' && previous != null) {
      for (final source in ['sessions', 'exams', 'homework']) {
        for (final row in _rows(source).where((r) => r['termId'] == targetId)) {
          final date = (row['date'] ?? row['dueDate']) as String;
          _require(
            date.compareTo(clean['startDate'] as String) >= 0 &&
                date.compareTo(clean['endDate'] as String) <= 0,
            'نطاق الفصل الجديد يستبعد سجلات دراسية مرتبطة',
          );
        }
      }
    }

    if (collection == 'students') {
      final codeId = _hash([clean['code']]);
      final code = read('studentCodes', codeId);
      _require(
        code == null || code['studentId'] == targetId,
        'كود الطالب مستخدم بالفعل',
      );
      if (previous != null && previous['code'] != clean['code']) {
        _db['studentCodes']?.remove(_hash([previous['code']]));
      }
      _put('studentCodes', codeId, {'studentId': targetId});
    }
    final stored = {
      ...clean,
      'createdAt': previous?['createdAt'] ?? _now(),
      'updatedAt': _now(),
    };
    _put(collection, targetId, stored);
    if (collection == 'students' &&
        previous != null &&
        previous['status'] != stored['status']) {
      // Keep membership in sync so home/attendance never count removed students.
      for (final enrollment in _rows(
        'enrollments',
      ).where((row) => row['studentId'] == targetId)) {
        _put('enrollments', enrollment['id'] as String, {
          ...enrollment,
          'status': stored['status'],
          'updatedAt': _now(),
        });
      }
    }
    _audit('saveRecord', {
      'collection': collection,
      'entityId': targetId,
      'studentId': collection == 'students' ? targetId : clean['studentId'],
      'academicYearId': clean['academicYearId'],
      'groupId': clean['groupId'],
      'before': previous,
      'after': clean,
    });
    return {'id': targetId};
  }

  Map<String, dynamic> report(
    String year,
    String from,
    String to, {
    String? group,
  }) {
    _identifier(year);
    if (group != null && group.isNotEmpty) _identifier(group);
    _require(
      _date(from) && _date(to) && from.compareTo(to) <= 0,
      'نطاق تاريخ غير صالح',
    );
    final selectedGroup = group != null && group.isNotEmpty ? group : null;
    final collections = [
      'enrollments',
      'attendanceRecords',
      'examResults',
      'homeworkSubmissions',
      'pointTransactions',
      'pointBalances',
      'studentBadges',
      'sessions',
      'exams',
      'homework',
    ];
    final data = {
      for (final name in collections)
        name: _all(
          name,
          year: year,
          group:
              [
                'pointBalances',
                'pointTransactions',
                'studentBadges',
              ].contains(name)
              ? null
              : selectedGroup,
        ),
    };
    final ids = data['enrollments']!.map((row) => row['studentId']).toSet();
    final history = {
      ...data,
      'pointTransactions': data['pointTransactions']!
          .where((r) => ids.contains(r['studentId']))
          .toList(),
    };
    final monthKeys = reportMonths(from, to);
    bool inRange(Map<String, dynamic> row) {
      final raw = '${row['date'] ?? row['createdAt'] ?? ''}';
      final date =
          row['date']?.toString() ??
          (DateTime.tryParse(raw) != null
              ? cairoToday(DateTime.parse(raw))
              : raw);
      return date.compareTo(from) >= 0 && date.compareTo(to) <= 0;
    }

    for (final name in [
      'attendanceRecords',
      'examResults',
      'homeworkSubmissions',
      'pointTransactions',
    ]) {
      data[name] = data[name]!
          .where(
            (row) =>
                inRange(row) &&
                (selectedGroup == null || ids.contains(row['studentId'])),
          )
          .toList();
    }
    data['pointBalances'] = data['pointBalances']!
        .where((row) => selectedGroup == null || ids.contains(row['studentId']))
        .toList();
    final students = _all('students')
        .where((row) => ids.contains(row['id']))
        .toList();
    final settings = read('settings', 'general') ?? {};
    final today = cairoToday();
    final studentRows = students.map((student) {
      final attendance = data['attendanceRecords']!
          .where((row) => row['studentId'] == student['id'])
          .toList();
      final grades = data['examResults']!
          .where(
            (row) => row['studentId'] == student['id'] && row['score'] != null,
          )
          .toList();
      final homework = data['homeworkSubmissions']!
          .where((row) => row['studentId'] == student['id'])
          .toList();
      final points = data['pointTransactions']!
          .where((row) => row['studentId'] == student['id'])
          .toList();
      final balance = data['pointBalances']!.where(
        (row) => row['studentId'] == student['id'],
      );
      return {
        'studentId': student['id'],
        'name': student['name'],
        'code': student['code'],
        'status': student['status'],
        'attendanceCount': attendance
            .where((r) => r['status'] != 'excused')
            .length,
        'examCount': grades.length,
        'homeworkCount': homework.length,
        'attendance': _attendanceRate(attendance),
        'present': attendance.where((r) => r['status'] == 'present').length,
        'excused': attendance.where((r) => r['status'] == 'excused').length,
        'absent': attendance.where((row) => row['status'] == 'absent').length,
        'late': attendance.where((row) => row['status'] == 'late').length,
        'examAverage': grades.isEmpty
            ? null
            : grades.fold<num>(
                    0,
                    (sum, row) =>
                        sum +
                        _percentage(
                          row['score'] as num,
                          row['maxScore'] as num,
                        ),
                  ) /
                  grades.length,
        'homework': homework.isEmpty
            ? null
            : 100 *
                  homework
                      .where(
                        (row) =>
                            row['status'] == 'submitted' ||
                            row['status'] == 'late',
                      )
                      .length /
                  homework.length,
        'earned': points.fold<num>(
          0,
          (sum, row) =>
              sum + ((row['amount'] as num) > 0 ? row['amount'] as num : 0),
        ),
        'deducted': points.fold<num>(
          0,
          (sum, row) =>
              sum + ((row['amount'] as num) < 0 ? -(row['amount'] as num) : 0),
        ),
        'balance': balance.isEmpty ? 0 : balance.first['balance'],
        ...evaluationGrades(
          sessionCount: attendance
              .where((row) => row['status'] != 'excused')
              .length,
          present: attendance.where((r) => r['status'] == 'present').length,
          late: attendance.where((r) => r['status'] == 'late').length,
          homework: homework,
          exams: grades,
        ),
      };
    }).toList();
    final groups = _all('groups', year: year)
        .where((row) => selectedGroup == null || row['id'] == selectedGroup)
        .toList();
    final ranked =
        _rank(
          students
              .map(
                (s) => {
                  'studentId': s['id'],
                  'balance':
                      data['pointBalances']!
                          .where((r) => r['studentId'] == s['id'])
                          .firstOrNull?['balance'] ??
                      0,
                  'badges': data['studentBadges']!
                      .where((b) => b['studentId'] == s['id'])
                      .map((b) => b['name'])
                      .toList(),
                },
              )
              .toList(),
        ).asMap().entries.map((entry) {
          final student = students.where(
            (row) => row['id'] == entry.value['studentId'],
          );
          return {
            ...entry.value,
            'rank': entry.key + 1,
            'name': student.isEmpty ? 'طالب' : student.first['name'],
            'code': student.isEmpty ? '' : student.first['code'],
          };
        }).toList();
    final period =
        _rank(
              studentRows
                  .map(
                    (row) => {
                      'studentId': row['studentId'],
                      'name': row['name'],
                      'code': row['code'],
                      'badges': data['studentBadges']!
                          .where((b) => b['studentId'] == row['studentId'])
                          .map((b) => b['name'])
                          .toList(),
                      'balance':
                          (row['earned'] as num) - (row['deducted'] as num),
                    },
                  )
                  .toList(),
            )
            .asMap()
            .entries
            .map((entry) => {...entry.value, 'rank': entry.key + 1})
            .toList();
    return {
      ...ReportAnalytics.build(
        students,
        history,
        from,
        to,
        monthKeys,
        cairoToday,
      ),
      'yearName': read('academicYears', year)?['name'] ?? year,
      'year': year,
      'today': today,
      'from': from,
      'to': to,
      'generatedAt': _now(),
      'totalGroups': groups.length,
      'archivedStudents': students
          .where((row) => row['status'] == 'archived')
          .length,
      'todaySessions': data['sessions']!
          .where((row) => row['date'] == today && row['status'] == 'active')
          .length,
      ..._todayStudentCounts(
        year,
        selectedGroup,
        rosterIds: students
            .where((row) => _isActiveStatus(row['status']))
            .map((row) => row['id'])
            .toSet(),
      ),
      'totalStudents': students.length,
      'activeStudents': students
          .where((row) => _isActiveStatus(row['status']))
          .length,
      'attendance': _attendanceRate(data['attendanceRecords']!),
      'earned': studentRows.fold<num>(
        0,
        (sum, row) => sum + (row['earned'] as num),
      ),
      'deducted': studentRows.fold<num>(
        0,
        (sum, row) => sum + (row['deducted'] as num),
      ),
      'students': studentRows,
      'leaderboard': ranked,
      'periodLeaderboard': period,
      'attention': studentRows
          .where(
            (row) =>
                row['attendance'] != null &&
                (row['attendance'] as num) <
                    ((settings['attendanceThreshold'] as num?) ?? 75),
          )
          .toList(),
      'pointsDistribution': {
        'positive': studentRows.where((s) => (s['balance'] as num) > 0).length,
        'zero': studentRows.where((s) => s['balance'] == 0).length,
        'negative': studentRows.where((s) => (s['balance'] as num) < 0).length,
      },
      'groupPerformance': groups
          .map(
            (row) => {
              ..._groupSummary(
                studentRows,
                data['enrollments']!,
                row['id'] as String,
              ),
              'name': row['name'],
              'attendance': _attendanceRate(
                data['attendanceRecords']!
                    .where((record) => record['groupId'] == row['id'])
                    .toList(),
              ),
            },
          )
          .toList(),
      'examTrends':
          (data['exams']!.where(inRange).toList()
                ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}')))
              .map((exam) {
                final grades = data['examResults']!
                    .where(
                      (row) =>
                          row['sourceId'] == exam['id'] && row['score'] != null,
                    )
                    .toList();
                return {
                  'name': exam['title'],
                  'date': exam['date'],
                  'highest': grades.isEmpty
                      ? null
                      : grades
                            .map(
                              (r) =>
                                  (r['score'] as num) /
                                  (r['maxScore'] as num) *
                                  100,
                            )
                            .reduce((a, b) => a > b ? a : b),
                  'lowest': grades.isEmpty
                      ? null
                      : grades
                            .map(
                              (r) =>
                                  (r['score'] as num) /
                                  (r['maxScore'] as num) *
                                  100,
                            )
                            .reduce((a, b) => a < b ? a : b),
                  'average': grades.isEmpty
                      ? null
                      : grades.fold<num>(
                              0,
                              (sum, row) =>
                                  sum +
                                  _percentage(
                                    row['score'] as num,
                                    row['maxScore'] as num,
                                  ),
                            ) /
                            grades.length,
                };
              })
              .toList(),
      'monthly': [
        for (final key in monthKeys)
          () {
            return {
              'month': key,
              'attendance': _attendanceRate(
                data['attendanceRecords']!
                    .where((row) => '${row['date']}'.startsWith(key))
                    .toList(),
              ),
            };
          }(),
      ],
      'upcomingSessions':
          (data['sessions']!
                  .where(
                    (row) =>
                        row['status'] == 'active' &&
                        '${row['date']}'.compareTo(today) >= 0,
                  )
                  .toList()
                ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}')))
              .take(6)
              .toList(),
      'upcomingExams':
          (data['exams']!
                  .where(
                    (row) =>
                        row['status'] == 'active' &&
                        '${row['date']}'.compareTo(today) >= 0,
                  )
                  .toList()
                ..sort((a, b) => '${a['date']}'.compareTo('${b['date']}')))
              .take(6)
              .toList(),
      'homeworkDeadlines':
          (data['homework']!
                  .where(
                    (row) =>
                        row['status'] == 'active' &&
                        '${row['dueDate']}'.compareTo(today) >= 0,
                  )
                  .toList()
                ..sort(
                  (a, b) => '${a['dueDate']}'.compareTo('${b['dueDate']}'),
                ))
              .take(6)
              .toList(),
    };
  }

  Map<String, dynamic> query(String action, Map<String, dynamic> data) {
    if (action == 'searchRecords') return _search(data['query']);
    if (action == 'calendarSessions') return _calendar(data);
    if (action == 'teacherBoard') return _teacherBoard(data);
    if (action == 'sessionLog') return _sessionLog();
    if (action == 'monthReport') return _monthReport();
    throw StateError('هذه العملية غير متاحة.');
  }

  /// Clears data that predates the simplified cohort. Runs once; later calls keep new records.
  Map<String, dynamic> purgeLegacyCohort() {
    final settings = read('settings', 'general') ?? {};
    if (settings['purgedGeneration'] == legacyPurgeGeneration) {
      return {'purged': false};
    }
    _db.clear();
    _put('settings', 'general', {'purgedGeneration': legacyPurgeGeneration});
    _audit('purgeLegacyCohort', {});
    return {'purged': true};
  }

  Map<String, dynamic> captureMonthReport(Map<String, dynamic> data) {
    prepareCohort();
    final rawDate = data['date'];
    final String recordedOn;
    if (rawDate == null || '$rawDate'.trim().isEmpty) {
      recordedOn = cairoToday();
    } else {
      _require(_date('$rawDate'), 'تاريخ غير صالح');
      recordedOn = '$rawDate';
    }
    final month = recordedOn.substring(0, 7);
    final firstDay = '$month-01';
    final existing = read('monthReports', month);
    if (existing != null) {
      return {'id': month, ...existing, 'created': false};
    }
    final settings = read('settings', 'general') ?? {};
    final year = settings['currentYearId'] as String?;
    final group = settings['currentGroupId'] as String?;
    _require(year != null && group != null, 'جهّز الدفعة أولًا');
    final previousMonth = shiftMonth(month, -1);
    final previous = read('monthReports', previousMonth);
    // Day-1 roster even if the teacher opens later in the month.
    final active = _activeCountAsOf(year!, group!, firstDay);
    final previousActive = (previous?['activeStudents'] as num?)?.toInt();
    final delta = previousActive == null ? null : active - previousActive;
    final trend = previousActive == null
        ? 'أول رصد'
        : delta! > 0
        ? 'زيادة'
        : delta < 0
        ? 'نقص'
        : 'مستقر';
    final top = (_teacherBoard({'month': previousMonth})['topThree'] as List)
        .cast<Map>()
        .where((row) => (row['score'] as num? ?? 0) > 0)
        .take(3)
        .map(
          (row) => {
            'studentId': row['studentId'],
            'name': row['name'],
            'present': row['present'],
            'sessionCount': row['sessionCount'],
            'homeworkSubmitted': row['homeworkSubmitted'],
            'examAverage': row['examAverage'],
            'attendanceGrade': row['attendanceGrade'],
            'homeworkGrade': row['homeworkGrade'],
            'formGrade': row['formGrade'],
            'evaluationGrade': row['evaluationGrade'],
            'score': row['score'],
            'rank': row['rank'],
            'payment': row['payment'],
          },
        )
        .toList();
    final stored = {
      'month': month,
      'capturedOn': firstDay,
      'recordedOn': recordedOn,
      'onFirstDay': true,
      'lateRecorded': recordedOn != firstDay,
      'activeStudents': active,
      'previousActive': previousActive,
      'delta': delta,
      'trend': trend,
      'previousMonth': previousMonth,
      'topThree': top,
      'rankingRule': rankingScoreRule,
    };
    _put('monthReports', month, stored);
    _audit('monthReport', {
      'month': month,
      'activeStudents': active,
      'trend': trend,
      'recordedOn': recordedOn,
    });
    return {'id': month, ...stored, 'created': true};
  }

  int _activeCountAsOf(String year, String group, String asOfDate) {
    final roster = _activeRosterIds(year, group);
    return _rows('students')
        .where(
          (row) =>
              roster.contains(row['id']) &&
              '${row['enrollmentDate'] ?? ''}'.compareTo(asOfDate) <= 0,
        )
        .length;
  }

  Map<String, dynamic>? _readCensus(String month) {
    final row = read('monthReports', month);
    if (row == null) return null;
    return {'id': month, ...row};
  }

  Map<String, dynamic> _monthReport() {
    final settings = read('settings', 'general') ?? {};
    _require(
      settings['currentYearId'] != null && settings['currentGroupId'] != null,
      'جهّز الدفعة أولًا',
    );
    final today = cairoToday();
    final month = today.substring(0, 7);
    final history = _rows('monthReports')
      ..sort((a, b) => '${b['id']}'.compareTo('${a['id']}'));
    final live = _teacherBoard({'month': month});
    return {
      'today': today,
      'month': month,
      'census': _readCensus(month),
      'liveActive': live['activeStudents'],
      'history': history,
      'attendanceRule': attendanceMonthRule,
      'rankingRule': rankingScoreRule,
    };
  }

  Map<String, dynamic> _sessionLog() {
    final settings = read('settings', 'general') ?? {};
    final yearValue = settings['currentYearId'] as String?;
    final groupValue = settings['currentGroupId'] as String?;
    _require(yearValue != null && groupValue != null, 'جهّز الدفعة أولًا');
    final year = yearValue!;
    final group = groupValue!;
    final roster = _activeRosterIds(year, group);
    final sessions =
        _rows('sessions')
            .where(
              (row) =>
                  row['academicYearId'] == year &&
                  row['groupId'] == group &&
                  row['status'] != 'archived',
            )
            .toList()
          ..sort((a, b) {
            final byDate = '${b['date']}'.compareTo('${a['date']}');
            if (byDate != 0) return byDate;
            final byTime = '${b['startTime']}'.compareTo('${a['startTime']}');
            return byTime != 0 ? byTime : '${b['id']}'.compareTo('${a['id']}');
          });
    final attendance = _rows('attendanceRecords');
    final rows = <Map<String, dynamic>>[];
    for (final session in sessions) {
      final latest = <dynamic, String>{};
      final matching =
          attendance
              .where(
                (row) =>
                    row['sourceId'] == session['id'] &&
                    row['groupId'] == group &&
                    roster.contains(row['studentId']),
              )
              .toList()
            ..sort(
              (a, b) => '${a['updatedAt'] ?? a['createdAt'] ?? ''}'.compareTo(
                '${b['updatedAt'] ?? b['createdAt'] ?? ''}',
              ),
            );
      for (final row in matching) {
        latest[row['studentId']] = '${row['status']}';
      }
      final present = latest.values
          .where((status) => status == 'present' || status == 'late')
          .length;
      rows.add({
        'id': session['id'],
        'title': session['title'],
        'date': session['date'],
        'startTime': session['startTime'],
        'present': present,
        'absent': latest.values.where((status) => status == 'absent').length,
        'excused': latest.values.where((status) => status == 'excused').length,
        'recorded': latest.length,
        'unrecorded': roster.length - latest.length,
        'students': roster.length,
      });
    }
    return {'rows': rows, 'students': roster.length};
  }

  // Today's cards count only the provided active roster (same list as activeStudents).
  // For multiple sessions, each student's latest valid session determines status.
  bool _isActiveStatus(dynamic status) => status != 'archived';

  Set<dynamic> _activeRosterIds(String year, String? group) {
    final memberIds = _rows('enrollments')
        .where(
          (r) =>
              r['academicYearId'] == year &&
              (group == null || r['groupId'] == group) &&
              _isActiveStatus(r['status']),
        )
        .map((r) => r['studentId'])
        .toSet();
    return _rows('students')
        .where(
          (r) => _isActiveStatus(r['status']) && memberIds.contains(r['id']),
        )
        .map((r) => r['id'])
        .toSet();
  }

  Map<String, int> _todayStudentCounts(
    String year,
    String? group, {
    Set<dynamic>? rosterIds,
  }) {
    final today = cairoToday();
    final activeIds = rosterIds ?? _activeRosterIds(year, group);
    if (activeIds.isEmpty) {
      return {
        'todayPresent': 0,
        'todayAbsent': 0,
        'todayExcused': 0,
        'todayUnrecorded': 0,
      };
    }
    final memberships = _rows('enrollments')
        .where(
          (r) =>
              r['academicYearId'] == year &&
              (group == null || r['groupId'] == group) &&
              _isActiveStatus(r['status']) &&
              activeIds.contains(r['studentId']),
        )
        .toList();
    final sessions = {
      for (final r in _rows('sessions').where(
        (r) =>
            r['academicYearId'] == year &&
            (group == null || r['groupId'] == group) &&
            _isActiveStatus(r['status']) &&
            r['date'] == today,
      ))
        r['id']: r,
    };
    final rows = _rows('attendanceRecords')
        .where(
          (r) =>
              r['academicYearId'] == year &&
              r['date'] == today &&
              activeIds.contains(r['studentId']) &&
              sessions.containsKey(r['sourceId']) &&
              r['groupId'] == sessions[r['sourceId']]!['groupId'] &&
              memberships.any(
                (m) =>
                    m['studentId'] == r['studentId'] &&
                    m['groupId'] == r['groupId'],
              ) &&
              const [
                'present',
                'late',
                'absent',
                'excused',
              ].contains(r['status']),
        )
        .toList();
    rows.sort((a, b) {
      final byTime = '${sessions[a['sourceId']]!['startTime']}'.compareTo(
        '${sessions[b['sourceId']]!['startTime']}',
      );
      if (byTime != 0) return byTime;
      final byUpdate = '${a['updatedAt'] ?? a['createdAt'] ?? ''}'.compareTo(
        '${b['updatedAt'] ?? b['createdAt'] ?? ''}',
      );
      return byUpdate != 0 ? byUpdate : '${a['id']}'.compareTo('${b['id']}');
    });
    final latest = <dynamic, dynamic>{
      for (final row in rows) row['studentId']: row['status'],
    };
    // Never count attendance for students outside the current roster.
    latest.removeWhere((id, _) => !activeIds.contains(id));
    return {
      'todayPresent': latest.values
          .where((v) => v == 'present' || v == 'late')
          .length,
      'todayAbsent': latest.values.where((v) => v == 'absent').length,
      'todayExcused': latest.values.where((v) => v == 'excused').length,
      'todayUnrecorded': activeIds.length - latest.length,
    };
  }

  Map<String, dynamic> _teacherBoard(Map<String, dynamic> data) {
    final settings = read('settings', 'general') ?? {};
    final year = settings['currentYearId'] as String?;
    final group = settings['currentGroupId'] as String?;
    _require(year != null && group != null, 'جهّز الدفعة أولًا');
    final today = cairoToday();
    final month = (data['month'] as String?)?.trim().isNotEmpty == true
        ? '${data['month']}'.trim()
        : today.substring(0, 7);
    _require(RegExp(r'^\d{4}-\d{2}$').hasMatch(month), 'شهر غير صالح');
    final from = '$month-01';
    final parts = month.split('-');
    final next = DateTime(int.parse(parts[0]), int.parse(parts[1]) + 1, 1);
    final until =
        '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}-01';
    final yearId = year!;
    final groupId = group!;
    final sessions = _rows('sessions')
        .where(
          (row) =>
              row['academicYearId'] == yearId &&
              row['groupId'] == groupId &&
              row['status'] != 'archived' &&
              '${row['date']}'.compareTo(from) >= 0 &&
              '${row['date']}'.compareTo(until) < 0,
        )
        .toList();
    final sessionIds = sessions.map((row) => row['id']).toSet();
    final sessionCount = sessions.length;
    final rosterIds = _activeRosterIds(yearId, groupId);
    final enrolledIds = _rows('enrollments')
        .where(
          (row) => row['academicYearId'] == yearId && row['groupId'] == groupId,
        )
        .map((row) => row['studentId'])
        .toSet();
    final students = _rows('students')
        .where((row) => enrolledIds.contains(row['id']))
        .toList();
    final active = students
        .where((row) => rosterIds.contains(row['id']))
        .toList();
    final attendance = _rows('attendanceRecords').where(
      (row) =>
          row['academicYearId'] == yearId &&
          row['groupId'] == groupId &&
          sessionIds.contains(row['sourceId']),
    );
    final homework = _rows('homeworkSubmissions').where(
      (row) =>
          row['academicYearId'] == yearId &&
          '${row['date'] ?? row['createdAt'] ?? ''}'.compareTo(from) >= 0 &&
          '${row['date'] ?? row['createdAt'] ?? ''}'.compareTo(until) < 0,
    );
    final exams = _rows('examResults').where(
      (row) =>
          row['academicYearId'] == yearId &&
          row['score'] != null &&
          '${row['date'] ?? ''}'.compareTo(from) >= 0 &&
          '${row['date'] ?? ''}'.compareTo(until) < 0,
    );
    final rows = active.map((student) {
      final id = student['id'];
      final att = attendance.where((row) => row['studentId'] == id).toList();
      final presentOnly = att.where((row) => row['status'] == 'present').length;
      final late = att.where((row) => row['status'] == 'late').length;
      final present = presentOnly + late;
      final absent = att.where((row) => row['status'] == 'absent').length;
      final hw = homework.where((row) => row['studentId'] == id).toList();
      final submitted = hw
          .where(
            (row) => row['status'] == 'submitted' || row['status'] == 'late',
          )
          .length;
      final grades = exams.where((row) => row['studentId'] == id).toList();
      final evaluation = evaluationGrades(
        sessionCount: sessionCount,
        present: presentOnly,
        late: late,
        homework: hw,
        exams: grades,
      );
      final rate = sessionCount == 0 ? null : present / sessionCount;
      final payment = attendanceTier(present, sessionCount);
      return {
        'studentId': id,
        'name': student['name'],
        'code': student['code'],
        'phone': student['phone'],
        'present': present,
        'absent': absent,
        'sessionCount': sessionCount,
        'attendanceRate': rate == null ? null : (rate * 100),
        'homeworkSubmitted': submitted,
        'examAverage': evaluation['examGrade'],
        'attendanceGrade': evaluation['attendanceGrade'],
        'homeworkGrade': evaluation['homeworkGrade'],
        'formGrade': evaluation['formGrade'],
        'evaluationGrade': evaluation['evaluationGrade'],
        'payment': payment,
        'fullMonth': payment == 'شهر كامل',
        'score': evaluation['evaluationGrade'] ?? 0,
      };
    }).toList();
    rows.sort((a, b) {
      final byScore = (b['score'] as num).compareTo(a['score'] as num);
      if (byScore != 0) return byScore;
      return '${a['name']}'.compareTo('${b['name']}');
    });
    final ranked = [
      for (var i = 0; i < rows.length; i++) {...rows[i], 'rank': i + 1},
    ];
    return {
      'month': month,
      'from': from,
      'until': until,
      'today': today,
      'sessionCount': sessionCount,
      'activeStudents': active.length,
      'totalStudents': students.length,
      'archivedStudents': students
          .where((row) => row['status'] == 'archived')
          .length,
      ..._todayStudentCounts(yearId, groupId, rosterIds: rosterIds),
      'fullMonthCount': ranked.where((row) => row['fullMonth'] == true).length,
      'halfMonthCount': ranked
          .where((row) => row['payment'] == 'نص شهر')
          .length,
      'belowHalfCount': ranked
          .where((row) => row['payment'] == 'أقل من النص')
          .length,
      'joinedThisMonth': active
          .where((row) => '${row['enrollmentDate']}'.startsWith(month))
          .length,
      'attendanceRule': attendanceMonthRule,
      'rankingRule': rankingScoreRule,
      'census': _readCensus(month),
      'topThree': ranked.take(3).toList(),
      'ranking': ranked,
      'students': ranked,
    };
  }

  Map<String, dynamic> exportBackup() {
    return {
      'version': 1,
      'generatedAt': _now(),
      'data': {
        for (final name in backupCollections)
          if (_rows(name).isNotEmpty) name: _rows(name),
      },
    };
  }

  void loadState(Map<String, dynamic> payload) {
    _db.clear();
    final data = payload['data'];
    if (data is! Map) return;
    for (final entry in data.entries) {
      if (!backupCollections.contains(entry.key) || entry.value is! List) {
        continue;
      }
      for (final row in entry.value as List) {
        if (row is! Map || row['id'] is! String) continue;
        final copy = Map<String, dynamic>.from(row);
        final id = copy.remove('id') as String;
        // Missing status from older data must not break roster counts.
        if (!copy.containsKey('status') &&
            const {
              'students',
              'enrollments',
              'sessions',
              'groups',
              'academicYears',
            }.contains('${entry.key}')) {
          copy['status'] = 'active';
        }
        _put('${entry.key}', id, copy);
      }
    }
  }

  Map<String, dynamic> _groupSummary(
    List<Map<String, dynamic>> students,
    List<Map<String, dynamic>> enrollments,
    String group,
  ) {
    final ids = enrollments
        .where((r) => r['groupId'] == group)
        .map((r) => r['studentId'])
        .toSet();
    final rows = students.where((s) => ids.contains(s['studentId'])).toList();
    num? average(String key) {
      final values = rows.where((r) => r[key] != null).toList();
      return values.isEmpty
          ? null
          : values.fold<num>(0, (n, r) => n + (r[key] as num)) / values.length;
    }

    return {
      'totalStudents': rows.length,
      'examAverage': average('examAverage'),
      'homework': average('homework'),
      'totalPoints': rows.fold<num>(0, (n, r) => n + (r['balance'] as num)),
    };
  }

  Map<String, dynamic> _activateYear(String id) {
    final year = _existing('academicYears', id);
    _require(year['status'] != 'archived', 'العام مؤرشف');
    final settings = read('settings', 'general') ?? {};
    settings['currentYearId'] = _identifier(id);
    _put('settings', 'general', settings);
    _audit('activateYear', {'academicYearId': id});
    return {'ok': true};
  }

  Map<String, dynamic> _saveSettings(Map<String, dynamic> data) {
    final threshold = data['attendanceThreshold'];
    _require(
      data['allowNegative'] is bool &&
          threshold is num &&
          threshold >= 0 &&
          threshold <= 100,
      'إعدادات غير صالحة',
    );
    final settings = read('settings', 'general') ?? {};
    settings['allowNegative'] = data['allowNegative'];
    settings['attendanceThreshold'] = threshold;
    for (final entry in {
      'absenceThreshold': [1, 1000, 3],
      'homeworkThreshold': [0, 100, 100],
      'declineThreshold': [1, 100, 10],
    }.entries) {
      final value = data[entry.key] ?? entry.value[2];
      _require(
        value is num &&
            value.isFinite &&
            value >= entry.value[0] &&
            value <= entry.value[1],
        'حد تنبيه غير صالح',
      );
      settings[entry.key] = value;
    }
    _put('settings', 'general', settings);
    _audit('settings', {});
    return {'ok': true};
  }

  Map<String, dynamic> _saveAcademic(Map<String, dynamic> input) {
    const expected = {
      'attendance': 'sessions',
      'exam': 'exams',
      'homework': 'homework',
    };
    final mode = input['mode'];
    final rows = input['rows'];
    _require(
      expected[mode] == input['sourceCollection'] &&
          rows is List &&
          rows.isNotEmpty &&
          rows.length <= 200,
      'سجل أو عدد طلاب غير صالح',
    );
    final typed = rows.cast<Map>();
    _require(
      typed.map((row) => row['studentId']).toSet().length == typed.length,
      'طالب مكرر',
    );
    const destinations = {
      'attendance': 'attendanceRecords',
      'exam': 'examResults',
      'homework': 'homeworkSubmissions',
    };
    final source = _existing(
      input['sourceCollection'] as String,
      '${input['sourceId']}',
    );
    _require(source['status'] != 'archived', 'السجل مؤرشف');
    _references(source);
    final settings = read('settings', 'general') ?? {};
    final prepared = <Map<String, dynamic>>[];
    for (final raw in typed) {
      final row = Map<String, dynamic>.from(raw);
      final studentId = _identifier(row['studentId']);
      _references({'studentId': studentId});
      final membership = read(
        'enrollments',
        _hash([studentId, source['academicYearId'], source['groupId']]),
      );
      _require(
        membership != null && membership['status'] != 'archived',
        'الطالب غير مسجل في المجموعة',
      );
      final statuses = mode == 'homework'
          ? ['submitted', 'missing', 'late', 'excused']
          : ['present', 'absent', 'late', 'excused'];
      _require(statuses.contains(row['status']), 'حالة غير صالحة');
      if (mode != 'attendance' && row['score'] != null) {
        _percentage(row['score'] as num, source['maxScore'] as num);
      }
      if (mode == 'homework' && row['formScore'] != null) {
        _percentage(row['formScore'] as num, source['maxScore'] as num);
      }
      final notes = '${row['notes'] ?? ''}';
      _require(notes.length <= 2000, 'ملاحظات غير صالحة');
      final recordId = _hash([input['sourceId'], studentId]);
      final prior = read(destinations[mode]!, recordId);
      _require(
        prior == null || row['updatedAt'] == prior['updatedAt'],
        'تم تعديل سجل الطالب من نافذة أخرى. أعد تحميله قبل الحفظ.',
      );
      final value = {
        'studentId': studentId,
        'sourceId': input['sourceId'],
        'academicYearId': source['academicYearId'],
        'groupId': source['groupId'],
        'status': row['status'],
        'notes': notes,
        'date': source['date'] ?? source['dueDate'],
        'createdAt': prior?['createdAt'] ?? _now(),
        'updatedAt': _now(),
        if (mode != 'attendance') ...{
          'score': row['score'],
          'maxScore': source['maxScore'],
        },
        if (mode == 'homework') 'formScore': row['formScore'],
      };
      final snapshot = prior == null
          ? (settings['pointsRules'] as List? ?? [])
          : (prior['pointsRules'] as List? ?? []);
      value['pointsRules'] = snapshot;
      value['autoAmount'] = PointsRules.amount(snapshot, mode as String, value);
      value['revision'] = (prior?['revision'] as num? ?? 0) + 1;
      final delta =
          (value['autoAmount'] as num) - (prior?['autoAmount'] as num? ?? 0);
      Map<String, dynamic>? automatic;
      if (delta != 0) {
        final balanceId = _hash([studentId, source['academicYearId']]);
        final balance =
            read('pointBalances', balanceId) ??
            {'balance': 0, 'earned': 0, 'deducted': 0};
        final next = (balance['balance'] as num) + delta;
        _require(
          settings['allowNegative'] == true || next >= 0,
          'رصيد النقاط غير كافٍ لتصحيح القاعدة',
        );
        final txId = _hash([
          'automatic',
          destinations[mode],
          recordId,
          value['revision'],
        ]);
        automatic = {
          'id': txId,
          'balanceId': balanceId,
          'balance': {
            'studentId': studentId,
            'academicYearId': source['academicYearId'],
            'balance': next,
            'earned': (balance['earned'] as num) + (delta > 0 ? delta : 0),
            'deducted': (balance['deducted'] as num) + (delta < 0 ? -delta : 0),
            'updatedAt': _now(),
          },
          'record': {
            'studentId': studentId,
            'academicYearId': source['academicYearId'],
            'amount': delta,
            'reason': prior == null
                ? 'تطبيق قاعدة نقاط دراسية'
                : 'تصحيح نقاط القاعدة الدراسية',
            'sourceType': 'academicRule',
            'sourceId': recordId,
            'sourceCollection': destinations[mode],
            'createdAt': _now(),
            'createdBy': 'local',
            'correctionReference': prior?['autoTransactionId'],
            'revision': value['revision'],
          },
        };
        value['autoTransactionId'] = txId;
      } else if (prior?['autoTransactionId'] != null) {
        value['autoTransactionId'] = prior!['autoTransactionId'];
      }
      prepared.add({
        'automatic': automatic,
        'collection': destinations[mode],
        'id': recordId,
        'value': value,
        'before': prior,
      });
    }
    for (final item in prepared) {
      final automatic = item['automatic'] as Map<String, dynamic>?;
      if (automatic != null) {
        _put(
          'pointTransactions',
          automatic['id'] as String,
          automatic['record'] as Map<String, dynamic>,
        );
        _put(
          'pointBalances',
          automatic['balanceId'] as String,
          automatic['balance'] as Map<String, dynamic>,
        );
      }
      _put(
        item['collection'] as String,
        item['id'] as String,
        item['value'] as Map<String, dynamic>,
      );
      _audit('academic', {
        'studentId': (item['value'] as Map)['studentId'],
        'academicYearId': source['academicYearId'],
        'groupId': source['groupId'],
        'collection': item['collection'],
        'entityId': item['id'],
        'before': item['before'],
        'after': item['value'],
      });
    }
    return {'count': rows.length};
  }

  Map<String, dynamic> _ledger(Map<String, dynamic> input, String kind) {
    final studentId = _identifier(input['studentId']);
    final year = _identifier(input['academicYearId']);
    final requestId = _identifier(input['requestId']);
    final fingerprint = _hash([input, kind]);
    final txId = _hash([requestId]);
    final duplicate = read('pointTransactions', txId);
    if (duplicate != null) {
      _require(
        duplicate['fingerprint'] == fingerprint,
        'مفتاح عملية مستخدم لطلب مختلف',
      );
      return {'id': txId};
    }
    _references({'studentId': studentId, 'academicYearId': year});
    final settings = read('settings', 'general') ?? {};
    final balanceId = _hash([studentId, year]);
    final prior =
        read('pointBalances', balanceId) ??
        {'balance': 0, 'earned': 0, 'deducted': 0};
    num? amount = input['amount'] as num?;
    var reason = input['reason'];
    String? reversal;
    Map<String, dynamic>? reward;
    if (kind == 'reverse') {
      final originalId = _identifier(input['transactionId']);
      final original = read('pointTransactions', originalId);
      _require(original != null, 'المعاملة الأصلية غير موجودة');
      reversal = originalId;
      _require(
        original!['studentId'] == studentId &&
            original['academicYearId'] == year &&
            original['reversalReference'] == null &&
            original['sourceType'] != 'reward' &&
            original['sourceType'] != 'academicRule',
        'لا يمكن عكس هذه المعاملة',
      );
      _require(read('reversals', originalId) == null, 'تم عكس المعاملة بالفعل');
      amount = -(original['amount'] as num);
    }
    if (kind == 'redeem') {
      reward = _existing('rewards', '${input['rewardId']}');
      final cost = reward['cost'];
      _require(
        reward['status'] == 'active' && cost is int && cost > 0,
        'المكافأة غير متاحة أو تكلفتها غير صالحة',
      );
      amount = -cost;
      reason = 'استبدال: ${reward['name']}';
    }
    _require(
      reason is String && reason.trim().isNotEmpty && reason.length <= 1000,
      'سبب العملية مطلوب',
    );
    _require(amount is int, 'النقاط يجب أن تكون عددًا صحيحًا غير صفري');
    final next = _points(
      prior['balance'] as num,
      amount!,
      kind == 'redeem' ? false : settings['allowNegative'] == true,
    );
    final record = {
      'studentId': studentId,
      'academicYearId': year,
      'amount': amount,
      'reason': reason.trim(),
      'sourceType': kind == 'redeem'
          ? 'reward'
          : kind == 'reverse'
          ? 'reversal'
          : 'manual',
      'sourceId': input['rewardId'] ?? input['transactionId'],
      'createdAt': _now(),
      'createdBy': 'local',
      'reversalReference': reversal,
      'fingerprint': fingerprint,
    };
    _put('pointTransactions', txId, record);
    _put('pointBalances', balanceId, {
      'studentId': studentId,
      'academicYearId': year,
      'balance': next,
      'earned': (prior['earned'] as num) + (amount > 0 ? amount : 0),
      'deducted': (prior['deducted'] as num) + (amount < 0 ? -amount : 0),
      'updatedAt': _now(),
    });
    if (reversal != null) {
      _put('reversals', reversal, {'transactionId': txId});
    }
    if (reward != null) {
      _put('rewardRedemptions', txId, {
        'studentId': studentId,
        'academicYearId': year,
        'rewardId': input['rewardId'],
        'cost': reward['cost'],
        'createdAt': _now(),
      });
    }
    _audit(kind == 'redeem' ? 'redeem' : 'points', {
      'studentId': studentId,
      'academicYearId': year,
      'entityId': txId,
      'amount': amount,
      'reason': reason.trim(),
    });
    return {'id': txId, 'balance': next};
  }

  Map<String, dynamic> _awardBadge(Map<String, dynamic> input) {
    final studentId = _identifier(input['studentId']);
    final year = _identifier(input['academicYearId']);
    _references({'studentId': studentId, 'academicYearId': year});
    final badge = _existing('badges', '${input['badgeId']}');
    _require(badge['status'] == 'active', 'الشارة مؤرشفة');
    final id = _hash([studentId, year, input['badgeId']]);
    _require(
      read('studentBadges', id) == null,
      'الطالب حصل على هذه الشارة بالفعل',
    );
    _put('studentBadges', id, {
      'studentId': studentId,
      'academicYearId': year,
      'badgeId': input['badgeId'],
      'name': badge['name'],
      'createdAt': _now(),
    });
    _audit('badge', {
      'studentId': studentId,
      'academicYearId': year,
      'badgeId': input['badgeId'],
    });
    return {'ok': true};
  }

  Map<String, dynamic> _importStudents(Object? rows) {
    _require(
      rows is List && rows.isNotEmpty && rows.length <= 100,
      'يسمح باستيراد ١٠٠ طالب في كل دفعة',
    );
    final clean = (rows as List)
        .map(
          (row) => _validate('students', Map<String, dynamic>.from(row as Map)),
        )
        .toList();
    _require(
      clean.map((row) => row['code']).toSet().length == clean.length,
      'أكواد مكررة في الملف',
    );
    for (final row in clean) {
      _require(
        read('studentCodes', _hash([row['code']])) == null,
        'الكود ${row['code']} موجود بالفعل',
      );
    }
    for (final row in clean) {
      final id = _newId();
      _put('students', id, {...row, 'createdAt': _now(), 'updatedAt': _now()});
      _put('studentCodes', _hash([row['code']]), {'studentId': id});
    }
    _audit('import', {'count': clean.length});
    return {'count': clean.length};
  }

  Map<String, dynamic> _restore(Map<String, dynamic> payload) {
    _require(
      payload['version'] == 1 && payload['data'] is Map,
      'نسخة احتياطية غير صالحة',
    );
    final entries = (payload['data'] as Map).entries.toList();
    _require(
      entries.every((entry) => backupCollections.contains(entry.key)),
      'مجموعة غير مسموحة',
    );
    final total = entries.fold<int>(0, (sum, entry) {
      if (entry.value is! List) return sum + 10000;
      return sum + (entry.value as List).length;
    });
    _require(
      total > 0 && total <= 400,
      'الاستعادة المباشرة تدعم ٤٠٠ سجل. للنسخ الأكبر استخدم الاستعادة الإدارية الموثقة.',
    );
    // An automatically prepared empty roster is still empty for restore purposes.
    final scaffoldOnly =
        read('settings', 'general')?['simpleCohort'] == true &&
        _rows('academicYears').length <= 1 &&
        _rows('groups').length <= 1 &&
        backupCollections
            .where(
              (name) => ![
                'academicYears',
                'groups',
                'settings',
                'activities',
              ].contains(name),
            )
            .every((name) => _rows(name).isEmpty);
    if (scaffoldOnly) _db.clear();
    for (final name in backupCollections) {
      _require(
        (_db[name] ?? {}).isEmpty,
        'الاستعادة تتطلب قاعدة بيانات فارغة لحماية السجلات الحالية',
      );
    }
    for (final entry in entries) {
      for (final row in entry.value as List) {
        _require(row is Map, 'سجل غير صالح');
        final copy = Map<String, dynamic>.from(row);
        final id = _identifier(copy.remove('id'));
        _put('${entry.key}', id, copy);
      }
    }
    final settings = Map<String, dynamic>.from(
      read('settings', 'general') ?? {},
    );
    settings['purgedGeneration'] = legacyPurgeGeneration;
    _put('settings', 'general', settings);
    _audit('restore', {'count': total});
    return {'count': total};
  }

  Map<String, dynamic> _evaluateAchievements(String year) {
    final y = _existing('academicYears', year);
    _require(y['status'] != 'archived', 'العام غير متاح');
    final rules = AchievementRules.validate(
      read('settings', 'general')?['achievementRules'] ?? [],
    );
    if (rules.isEmpty) return {'count': 0};
    final result = report(
      year,
      y['startDate'] as String,
      y['endDate'] as String,
    );
    var count = 0;
    for (final student in result['students'] as List) {
      if (student['status'] != 'active') continue;
      for (final rule in rules) {
        if (!AchievementRules.eligible(rule, student as Map)) continue;
        final id = _hash([student['studentId'], year, rule['badgeId']]);
        final badge = _existing('badges', rule['badgeId'] as String);
        if (badge['status'] != 'active' || read('studentBadges', id) != null) {
          continue;
        }
        final evidence = {
          'metric': rule['metric'],
          'value': student[rule['metric']],
          'generatedAt': result['generatedAt'],
        };
        _put('studentBadges', id, {
          'studentId': student['studentId'],
          'academicYearId': year,
          'badgeId': rule['badgeId'],
          'name': badge['name'],
          'createdAt': _now(),
          'criteriaSnapshot': rule,
          'evidence': evidence,
        });
        _put('notifications', _hash(['achievement', id]), {
          'studentId': student['studentId'],
          'academicYearId': year,
          'category': 'achievement',
          'description': 'إنجاز جديد: ${student['name']} • ${badge['name']}',
          'createdAt': _now(),
          'read': false,
        });
        _audit('badge', {
          'studentId': student['studentId'],
          'academicYearId': year,
          'badgeId': rule['badgeId'],
          'evidence': evidence,
        });
        count++;
      }
    }
    return {'count': count};
  }

  Map<String, dynamic> _markRead(Object? id) {
    final key = _identifier(id);
    final row = _db['notifications']?[key];
    _require(row != null, 'السجل المرتبط غير موجود');
    row!['read'] = true;
    return {'ok': true};
  }

  Map<String, dynamic> _refreshNotifications() {
    final settings = read('settings', 'general') ?? {};
    final year = settings['currentYearId'];
    if (year is! String || year.isEmpty) return {'count': 0};
    final today = cairoToday();
    final parts = today.split('-').map(int.parse).toList();
    final start = DateTime.utc(
      parts[0],
      parts[1],
      parts[2],
    ).subtract(const Duration(days: 30));
    final from =
        '${start.year.toString().padLeft(4, '0')}-${start.month.toString().padLeft(2, '0')}-${start.day.toString().padLeft(2, '0')}';
    final built = report(year, from, today);
    _evaluateAchievements(year);
    final candidates = <Map<String, dynamic>>[];
    for (final performance in built['performance'] as List) {
      if (performance['examChange'] != null &&
          performance['examChange'] <=
              -((settings['declineThreshold'] as num?) ?? 10)) {
        candidates.add({
          'id': _hash(['decline', performance['studentId'], today]),
          'studentId': performance['studentId'],
          'category': 'performance',
          'description':
              'تراجع آخر اختبارين: ${performance['name']} (${(performance['examChange'] as num).toStringAsFixed(1)} نقطة مئوية)',
        });
      }
    }
    for (final student in built['students'] as List) {
      final eligible = _rows('rewards')
          .where(
            (r) =>
                r['status'] == 'active' &&
                (r['cost'] as num) <= (student['balance'] as num),
          )
          .length;
      if (eligible > 0) {
        candidates.add({
          'id': _hash(['eligible', student['studentId'], today]),
          'studentId': student['studentId'],
          'category': 'reward',
          'description': 'مكافآت متاحة: ${student['name']} ($eligible)',
        });
      }
    }
    for (final student in built['attention'] as List) {
      candidates.add({
        'id': _hash(['attendance', student['studentId'], today]),
        'studentId': student['studentId'],
        'description':
            'انخفاض حضور ${student['name']} إلى ${(student['attendance'] as num).toStringAsFixed(1)}٪',
        'category': 'attendance',
      });
    }
    for (final student in built['students'] as List) {
      if ((student['absent'] as num) >=
          ((settings['absenceThreshold'] as num?) ?? 3)) {
        candidates.add({
          'id': _hash(['absences', student['studentId'], today]),
          'studentId': student['studentId'],
          'description':
              'غياب متكرر: ${student['name']} (${student['absent']})',
          'category': 'attendance',
        });
      }
      if (student['homework'] != null &&
          (student['homework'] as num) <
              ((settings['homeworkThreshold'] as num?) ?? 100)) {
        candidates.add({
          'id': _hash(['homework', student['studentId'], today]),
          'studentId': student['studentId'],
          'description': 'متابعة الواجبات: ${student['name']}',
          'category': 'homework',
        });
      }
    }
    for (final event in [
      ...(built['upcomingSessions'] as List),
      ...(built['upcomingExams'] as List),
    ]) {
      candidates.add({
        'id': _hash(['event', event['id'], today]),
        'description': 'موعد قادم: ${event['title']} • ${event['date']}',
        'category': 'upcoming',
      });
    }
    for (final row in candidates) {
      final id = row['id'] as String;
      if (read('notifications', id) != null) continue;
      final data = Map<String, dynamic>.from(row)..remove('id');
      _put('notifications', id, {
        ...data,
        'academicYearId': year,
        'createdAt': _now(),
        'read': false,
      });
    }
    return {'count': candidates.length};
  }

  Map<String, dynamic> _search(Object? query) {
    _require(
      query is String && query.trim().length >= 2 && query.length <= 80,
      'اكتب حرفين على الأقل',
    );
    final text = (query as String).trim();
    final results = <Map<String, dynamic>>[];
    for (final row in _rows('students').take(200)) {
      if ('${row['name']}'.startsWith(text) ||
          '${row['code']}'.startsWith(text)) {
        results.add({
          'id': row['id'],
          'collection': 'students',
          'name': row['name'],
          'code': row['code'] ?? '',
        });
      }
      if (results.length == 20) break;
    }
    final groups = <Map<String, dynamic>>[];
    for (final row in _rows('groups')) {
      if ('${row['name']}'.startsWith(text)) {
        groups.add({
          'id': row['id'],
          'collection': 'groups',
          'name': row['name'],
          'code': '',
        });
      }
      if (groups.length == 20) break;
    }
    final unique = <String, Map<String, dynamic>>{};
    for (final row in [...results, ...groups]) {
      unique['${row['collection']}${row['id']}'] = row;
    }
    return {'results': unique.values.toList()};
  }

  Map<String, dynamic> _calendar(Map<String, dynamic> input) {
    final year = _identifier(input['year']);
    final group = input['group'];
    if (group != null && '$group'.isNotEmpty) _identifier(group);
    _require(_date('${input['date']}'), 'تاريخ غير صالح');
    final rows = _rows('sessions')
        .where(
          (row) =>
              row['academicYearId'] == year &&
              row['date'] == input['date'] &&
              (group == null || '$group'.isEmpty || row['groupId'] == group) &&
              row['status'] == 'active',
        )
        .toList();
    _require(rows.length <= 200, 'ضيّق البحث باختيار مجموعة');
    rows.sort((a, b) => '${a['startTime']}'.compareTo('${b['startTime']}'));
    return {'rows': rows};
  }

  Map<String, dynamic> _validate(
    String? collection,
    Map<String, dynamic>? input,
  ) {
    final schema = schemas[collection];
    _require(schema != null, 'نوع سجل غير مدعوم');
    _require(input != null, 'بيانات غير صالحة');
    final result = <String, dynamic>{};
    for (final spec in schema!) {
      final optional = spec.endsWith('?');
      final key = spec.replaceAll('?', '');
      final value = input![key];
      if (key == 'maxScore' || key == 'cost') {
        _require(value is num && value.isFinite, 'قيمة رقمية غير صالحة');
        final cents = value * 100;
        _require(
          (cents - cents.roundToDouble()).abs() < 1e-6 &&
              cents.abs() <= 9007199254740991 &&
              value >= 0.01 &&
              value <= 1000000,
          'قيمة رقمية غير صالحة',
        );
        if (key == 'cost') {
          _require(
            value == value.roundToDouble() && value > 0,
            'تكلفة المكافأة عدد صحيح موجب',
          );
          result[key] = value.round();
        } else {
          result[key] = value;
        }
        continue;
      }
      _require(
        optional
            ? value == null || value is String
            : value is String && value.trim().isNotEmpty,
        'أكمل الحقول المطلوبة',
      );
      final text = ('${value ?? ''}').trim();
      _require(text.length <= 2000, 'النص أطول من المسموح');
      if (key.endsWith('Id') && text.isNotEmpty) _identifier(text);
      if ((key.endsWith('Date') || key == 'date') && text.isNotEmpty) {
        _require(_date(text), 'تاريخ غير صالح');
      }
      if (key.endsWith('Time') && text.isNotEmpty) {
        _require(
          RegExp(r'^([01]\d|2[0-3]):[0-5]\d$').hasMatch(text),
          'وقت غير صالح',
        );
      }
      if ((key == 'phone' || key == 'guardianPhone') && text.isNotEmpty) {
        _require(
          RegExp(r'^\+?[0-9 ()-]{7,20}$').hasMatch(text),
          'رقم هاتف غير صالح',
        );
      }
      result[key] = text;
    }
    if (collection == 'academicYears' || collection == 'terms') {
      _require(
        (result['startDate'] as String).compareTo(result['endDate'] as String) <
            0,
        'نهاية العام يجب أن تلي بدايته',
      );
    }
    if (collection == 'sessions') {
      _require(
        (result['startTime'] as String).compareTo(result['endTime'] as String) <
            0,
        'وقت النهاية يجب أن يلي البداية',
      );
    }
    result['status'] = input!['status'] == 'archived' ? 'archived' : 'active';
    return result;
  }

  void _references(Map<String, dynamic> data) {
    final year = data['academicYearId'];
    if (year != null && '$year'.isNotEmpty) {
      final record = _existing('academicYears', '$year');
      _require(record['status'] != 'archived', 'العام الدراسي مؤرشف');
      if (data['startDate'] != null && data['endDate'] != null) {
        _require(
          (data['startDate'] as String).compareTo(
                    record['startDate'] as String,
                  ) >=
                  0 &&
              (data['endDate'] as String).compareTo(
                    record['endDate'] as String,
                  ) <=
                  0,
          'الفصل يجب أن يقع داخل العام الدراسي',
        );
      }
    }
    final termId = data['termId'];
    if (termId != null && '$termId'.isNotEmpty) {
      final term = _existing('terms', '$termId');
      _require(
        term['academicYearId'] == year && term['status'] != 'archived',
        'الفصل لا يتبع العام المحدد أو مؤرشف',
      );
      final date = data['date'] ?? data['dueDate'];
      if (date != null) {
        _require(
          (date as String).compareTo(term['startDate'] as String) >= 0 &&
              date.compareTo(term['endDate'] as String) <= 0,
          'التاريخ خارج نطاق الفصل الدراسي',
        );
      }
    }
    final group = data['groupId'];
    if (group != null && '$group'.isNotEmpty) {
      final record = _existing('groups', '$group');
      _require(
        record['academicYearId'] == year && record['status'] != 'archived',
        'المجموعة لا تتبع العام المحدد أو مؤرشفة',
      );
    }
    final student = data['studentId'];
    if (student != null && '$student'.isNotEmpty) {
      final record = _existing('students', '$student');
      _require(record['status'] != 'archived', 'الطالب مؤرشف');
    }
  }

  Map<String, dynamic> _existing(String collection, String id) {
    final row = read(collection, _identifier(id));
    _require(row != null, 'السجل المرتبط غير موجود');
    return row!;
  }

  List<Map<String, dynamic>> _all(
    String collection, {
    String? year,
    String? group,
  }) {
    final rows = _rows(collection).where((row) {
      if (year != null && row['academicYearId'] != year) return false;
      if (group != null && row['groupId'] != group) return false;
      return true;
    }).toList();
    _require(
      rows.length <= 5000,
      'حجم البيانات يتطلب تصديرًا مجزأً من الخادم. ضيّق نطاق التقرير.',
    );
    return rows;
  }

  List<Map<String, dynamic>> _rows(String collection) => (_db[collection] ?? {})
      .entries
      .map(
        (entry) => {'id': entry.key, ...Map<String, dynamic>.from(entry.value)},
      )
      .toList();

  void _put(String collection, String id, Map<String, dynamic> data) {
    final copy = Map<String, dynamic>.from(data)..remove('id');
    _db.putIfAbsent(collection, () => {})[id] = copy;
  }

  void _audit(String type, Map<String, dynamic> details) {
    _put('activities', _newId(), {
      'type': type,
      'actor': 'local',
      'description': _labels[type] ?? type,
      'createdAt': _now(),
      ...details,
    });
  }

  void _require(bool condition, String message) {
    if (!condition) throw StateError(message);
  }

  String _identifier(Object? value) {
    _require(
      value is String && RegExp(r'^[a-zA-Z0-9_-]{1,150}$').hasMatch(value),
      'معرف غير صالح',
    );
    return value as String;
  }

  bool _date(String text) {
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text)) return false;
    final parts = text.split('-').map(int.parse).toList();
    final parsed = DateTime.utc(parts[0], parts[1], parts[2]);
    return parsed.year == parts[0] &&
        parsed.month == parts[1] &&
        parsed.day == parts[2];
  }

  num _points(num balance, num amount, bool allowNegative) {
    _require(
      amount is int && amount != 0 && amount.abs() <= 1000000,
      'النقاط يجب أن تكون عددًا صحيحًا غير صفري',
    );
    _require(
      balance is int || balance == balance.roundToDouble(),
      'رصيد غير صالح',
    );
    final result = balance + amount;
    _require(
      result == result.roundToDouble() && result.abs() <= 9007199254740991,
      'الرصيد تجاوز الحد',
    );
    _require(allowNegative || result >= 0, 'رصيد النقاط غير كافٍ');
    return result;
  }

  double _percentage(num score, num maximum) {
    _require(
      score.isFinite && maximum > 0 && score >= 0 && score <= maximum,
      'الدرجة خارج النطاق',
    );
    return score / maximum * 100;
  }

  double? _attendanceRate(List<Map<String, dynamic>> rows) {
    final counted = rows.where((row) => row['status'] != 'excused').toList();
    if (counted.isEmpty) return null;
    return 100 *
        counted
            .where(
              (row) => row['status'] == 'present' || row['status'] == 'late',
            )
            .length /
        counted.length;
  }

  List<Map<String, dynamic>> _rank(List<Map<String, dynamic>> rows) {
    final copy = [...rows];
    copy.sort((a, b) {
      final byBalance = (b['balance'] as num).compareTo(a['balance'] as num);
      if (byBalance != 0) return byBalance;
      return '${a['studentId']}'.compareTo('${b['studentId']}');
    });
    return copy;
  }

  String _hash(Object? value) =>
      sha256.convert(utf8.encode(jsonEncode(value))).toString();

  String _newId() {
    _sequence += 1;
    return 'r${DateTime.now().microsecondsSinceEpoch}$_sequence';
  }

  String _now() => DateTime.now().toUtc().toIso8601String();
}

bool _timeZonesReady = false;
String cairoToday([DateTime? instant]) {
  if (!_timeZonesReady) {
    tzdata.initializeTimeZones();
    _timeZonesReady = true;
  }
  final cairo = tz.TZDateTime.from(
    instant ?? DateTime.now(),
    tz.getLocation('Africa/Cairo'),
  );
  return '${cairo.year.toString().padLeft(4, '0')}-${cairo.month.toString().padLeft(2, '0')}-${cairo.day.toString().padLeft(2, '0')}';
}

const legacyPurgeGeneration = '2026-12';

const attendanceMonthRule =
    'الحاضر والمتأخر يُحسبان حصة. ٥ أو ٦ حصص = نص شهر. أكثر من ٦ حصص = شهر كامل. أقل من ٥ = لم يكتمل نص الشهر.';

const rankingScoreRule =
    'ترتيب التوب ٣ من متوسط ٤ درجات: الحضور، الواجب، شكل الواجب، والامتحان.';

/// Converts attendance + homework + form + exams into report grades (0–100).
Map<String, num?> evaluationGrades({
  required int sessionCount,
  required int present,
  required int late,
  required List homework,
  required List exams,
}) {
  // Present = 100, late = 70, absent/unrecorded = 0 against the month sessions.
  final attendanceGrade = sessionCount <= 0
      ? null
      : ((present * 100) + (late * 70)) / sessionCount;

  final scoredHomework = homework
      .where(
        (row) => row is Map && row['score'] != null && row['maxScore'] != null,
      )
      .cast<Map>()
      .toList();
  num? homeworkGrade;
  if (scoredHomework.isNotEmpty) {
    homeworkGrade =
        scoredHomework.fold<num>(
          0,
          (sum, row) =>
              sum + ((row['score'] as num) / (row['maxScore'] as num) * 100),
        ) /
        scoredHomework.length;
  } else if (homework.isNotEmpty) {
    final submitted = homework
        .where(
          (row) =>
              row is Map &&
              (row['status'] == 'submitted' || row['status'] == 'late'),
        )
        .length;
    homeworkGrade = 100 * submitted / homework.length;
  }

  final formed = homework
      .where(
        (row) =>
            row is Map && row['formScore'] != null && row['maxScore'] != null,
      )
      .cast<Map>()
      .toList();
  final formGrade = formed.isEmpty
      ? null
      : formed.fold<num>(
              0,
              (sum, row) =>
                  sum +
                  ((row['formScore'] as num) / (row['maxScore'] as num) * 100),
            ) /
            formed.length;

  final gradedExams = exams
      .where(
        (row) => row is Map && row['score'] != null && row['maxScore'] != null,
      )
      .cast<Map>()
      .toList();
  final examGrade = gradedExams.isEmpty
      ? null
      : gradedExams.fold<num>(
              0,
              (sum, row) =>
                  sum +
                  ((row['score'] as num) / (row['maxScore'] as num) * 100),
            ) /
            gradedExams.length;

  final parts = [
    attendanceGrade,
    homeworkGrade,
    formGrade,
    examGrade,
  ].whereType<num>().toList();
  final evaluationGrade = parts.isEmpty
      ? null
      : parts.fold<num>(0, (sum, value) => sum + value) / parts.length;

  return {
    'attendanceGrade': attendanceGrade,
    'homeworkGrade': homeworkGrade,
    'formGrade': formGrade,
    'examGrade': examGrade,
    'evaluationGrade': evaluationGrade,
  };
}

const arabicMonthNames = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String attendanceTier(int present, int sessionCount) {
  if (sessionCount == 0) return 'لا حصص بعد';
  if (present > 6) return 'شهر كامل';
  if (present >= 5) return 'نص شهر';
  return 'أقل من النص';
}

String shiftMonth(String month, int delta) {
  final parts = month.split('-');
  final next = DateTime(int.parse(parts[0]), int.parse(parts[1]) + delta, 1);
  return '${next.year.toString().padLeft(4, '0')}-${next.month.toString().padLeft(2, '0')}';
}

String arabicMonthLabel(String? month) {
  if (month == null || !RegExp(r'^\d{4}-\d{2}$').hasMatch(month)) {
    return month ?? '';
  }
  final parts = month.split('-');
  return '${arabicMonthNames[int.parse(parts[1]) - 1]} ${parts[0]}';
}

String arabicDayLabel(String? iso) {
  if (iso == null || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(iso)) {
    return iso ?? '';
  }
  final parts = iso.split('-');
  return '${int.parse(parts[2])} ${arabicMonthNames[int.parse(parts[1]) - 1]} ${parts[0]}';
}

String monthTrendText(Map census) {
  final trend = census['trend'];
  final previous = arabicMonthLabel('${census['previousMonth']}');
  final delta = (census['delta'] as num?)?.abs() ?? 0;
  if (trend == 'زيادة') return 'الطلاب زادوا $delta عن $previous.';
  if (trend == 'نقص') return 'الطلاب قلّوا $delta عن $previous.';
  if (trend == 'مستقر') return 'عدد الطلاب مستقر مثل $previous.';
  return 'هذا أول شهر يُحفظ فيه عدد الطلاب النشطين.';
}

List<String> reportMonths(String from, String to) {
  var cursor = DateTime.parse('${from.substring(0, 7)}-01');
  final months = <String>[];
  while (cursor
          .toIso8601String()
          .substring(0, 7)
          .compareTo(to.substring(0, 7)) <=
      0) {
    months.add(cursor.toIso8601String().substring(0, 7));
    if (months.length > 60) {
      throw StateError('اختر نطاقًا لا يزيد عن خمس سنوات');
    }
    cursor = DateTime(cursor.year, cursor.month + 1);
  }
  return months;
}
