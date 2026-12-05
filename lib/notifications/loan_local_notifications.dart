import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../backend/supabase_backend.dart';

enum LoanReminderKind { oneDay, oneHour, due, overdueDaily }

class LoanReminderPlan {
  const LoanReminderPlan({
    required this.id,
    required this.loanId,
    required this.kind,
    required this.title,
    required this.body,
    required this.scheduledAt,
    this.repeatsDaily = false,
  });

  final int id;
  final String loanId;
  final LoanReminderKind kind;
  final String title;
  final String body;
  final DateTime scheduledAt;
  final bool repeatsDaily;
}

class LoanReminderPlanner {
  const LoanReminderPlanner._();

  static List<LoanReminderPlan> build({
    required LocalAccount account,
    required Iterable<LoanRecord> loans,
    required bool enabled,
    required DateTime now,
  }) {
    if (!enabled) return const [];

    final plans = <LoanReminderPlan>[];
    final nowUtc = now.toUtc();
    final nowLocal = now.toLocal();
    for (final loan in loans) {
      if (loan.status != 'active' ||
          loan.dueAt == null ||
          (account.role != 'admin' && loan.uid != account.uid)) {
        continue;
      }

      final dueAt = loan.dueAt!;
      final untilDue = dueAt.toUtc().difference(nowUtc);
      final subject = account.role == 'admin' && loan.borrowerName.isNotEmpty
          ? '${loan.itemName} - ${loan.borrowerName}'
          : loan.itemName;

      if (untilDue > const Duration(days: 1)) {
        plans.add(
          _plan(
            loan,
            LoanReminderKind.oneDay,
            'Batas pengembalian mendekat',
            'Pengembalian $subject kurang dari 24 jam lagi.',
            dueAt.subtract(const Duration(days: 1)),
          ),
        );
      }
      if (untilDue > const Duration(hours: 1)) {
        plans.add(
          _plan(
            loan,
            LoanReminderKind.oneHour,
            'Pengembalian dalam 1 jam',
            'Segera kembalikan $subject sebelum batas waktu.',
            dueAt.subtract(const Duration(hours: 1)),
          ),
        );
      }
      if (untilDue > Duration.zero) {
        plans.add(
          _plan(
            loan,
            LoanReminderKind.due,
            'Waktu pengembalian tiba',
            'Batas pengembalian $subject telah tiba. Segera catat pengembalian.',
            dueAt,
          ),
        );
      }

      var nextOverdue = _nextLocalDayAt(dueAt.toLocal());
      while (!nextOverdue.isAfter(nowLocal)) {
        nextOverdue = _nextLocalDayAt(nextOverdue);
      }
      plans.add(
        _plan(
          loan,
          LoanReminderKind.overdueDaily,
          'Pengembalian belum tercatat',
          'Periksa pengembalian $subject yang melewati batas waktu.',
          nextOverdue,
          repeatsDaily: true,
        ),
      );
    }
    return plans;
  }

  static LoanReminderPlan _plan(
    LoanRecord loan,
    LoanReminderKind kind,
    String title,
    String body,
    DateTime scheduledAt, {
    bool repeatsDaily = false,
  }) {
    return LoanReminderPlan(
      id: _notificationId('${loan.id}:${kind.name}'),
      loanId: loan.id,
      kind: kind,
      title: title,
      body: body,
      scheduledAt: scheduledAt,
      repeatsDaily: repeatsDaily,
    );
  }

  static DateTime _nextLocalDayAt(DateTime value) => DateTime(
    value.year,
    value.month,
    value.day + 1,
    value.hour,
    value.minute,
  );

  static int _notificationId(String value, {bool activity = false}) {
    var hash = 0x811c9dc5;
    for (final codeUnit in value.codeUnits) {
      hash = ((hash ^ codeUnit) * 0x01000193) & 0xffffffff;
    }
    final id = hash & 0x3fffffff;
    return activity ? id | 0x40000000 : id;
  }
}

class LoanLocalNotifications {
  LoanLocalNotifications._();

  static final instance = LoanLocalNotifications._();

  static const _channelId = 'loan_activity';
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      _channelId,
      'Notifikasi peminjaman',
      channelDescription:
          'Pembaruan pengajuan, pengingat tenggat, dan pengembalian barang.',
      importance: Importance.high,
      priority: Priority.high,
      category: AndroidNotificationCategory.reminder,
      visibility: NotificationVisibility.public,
      enableVibration: true,
      playSound: true,
    ),
  );

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  bool get _isAndroid =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !const bool.fromEnvironment('FLUTTER_TEST');

  bool get isSupported => _isAndroid;

  Future<void> initialize() async {
    if (!_isAndroid || _initialized) return;

    timezone_data.initializeTimeZones();
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));
    await _plugin.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await android?.createNotificationChannel(
      const AndroidNotificationChannel(
        _channelId,
        'Notifikasi peminjaman',
        description:
            'Pembaruan pengajuan, pengingat tenggat, dan pengembalian barang.',
        importance: Importance.high,
        playSound: true,
        enableVibration: true,
        showBadge: true,
      ),
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    if (!_isAndroid) return false;
    await initialize();
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    return await android?.requestNotificationsPermission() ?? true;
  }

  Future<void> syncLoans({
    required LocalAccount account,
    required Iterable<LoanRecord> loans,
    required bool enabled,
  }) async {
    if (!_isAndroid) return;
    await initialize();

    final reminders = LoanReminderPlanner.build(
      account: account,
      loans: loans,
      enabled: enabled,
      now: DateTime.now(),
    );
    await _plugin.cancelAllPendingNotifications();
    for (final reminder in reminders) {
      await _plugin.zonedSchedule(
        reminder.id,
        reminder.title,
        reminder.body,
        timezone.TZDateTime.from(reminder.scheduledAt, timezone.local),
        _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: reminder.repeatsDaily
            ? DateTimeComponents.time
            : null,
        payload: 'loan:${reminder.loanId}',
      );
    }
  }

  Future<void> showLoanUpdate({
    required LocalAccount account,
    required LoanRecord loan,
  }) async {
    if (!_isAndroid) return;
    await initialize();

    final title = switch (loan.status) {
      'pending' =>
        account.role == 'admin'
            ? 'Pengajuan peminjaman baru'
            : 'Pengajuan peminjaman dikirim',
      'approved' => 'Peminjaman disetujui',
      'active' => 'Barang berhasil dipinjam',
      'returned' => 'Pengembalian tercatat',
      'rejected' => 'Pengajuan peminjaman ditolak',
      _ => 'Status peminjaman diperbarui',
    };
    final subject = account.role == 'admin' && loan.borrowerName.isNotEmpty
        ? '${loan.itemName} - ${loan.borrowerName}'
        : loan.itemName;
    final body = switch (loan.status) {
      'pending' =>
        account.role == 'admin'
            ? '$subject menunggu persetujuan.'
            : 'Pengajuan $subject menunggu persetujuan Administrator.',
      'approved' => 'Pengajuan $subject telah disetujui.',
      'active' => 'Peminjaman $subject telah dimulai.',
      'returned' => 'Pengembalian $subject telah dicatat.',
      'rejected' => 'Pengajuan $subject tidak disetujui.',
      _ => 'Ada perubahan pada peminjaman $subject.',
    };

    await _plugin.show(
      LoanReminderPlanner._notificationId(loan.id, activity: true),
      title,
      body,
      _details,
      payload: 'loan:${loan.id}',
    );
  }

  Future<void> showRemoteMessage({
    required int id,
    required String title,
    required String body,
    String? payload,
  }) async {
    if (!_isAndroid) return;
    await initialize();
    await _plugin.show(id, title, body, _details, payload: payload);
  }
}
