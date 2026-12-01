import 'package:flutter_test/flutter_test.dart';
import 'package:inventoryfti/backend/supabase_backend.dart';
import 'package:inventoryfti/notifications/loan_local_notifications.dart';

void main() {
  const student = LocalAccount(
    uid: 'student-1',
    name: 'Mahasiswa',
    email: 'student@example.com',
    role: 'mhs',
  );
  final now = DateTime.utc(2026, 12, 1, 8);

  test('plans reminders only for the signed-in borrower active loans', () {
    final dueAt = now.add(const Duration(hours: 36));
    final plans = LoanReminderPlanner.build(
      account: student,
      loans: [
        _loan('own-active', student.uid, 'active', dueAt),
        _loan('other-active', 'student-2', 'active', dueAt),
        _loan('own-returned', student.uid, 'returned', dueAt),
      ],
      enabled: true,
      now: now,
    );

    expect(plans.map((plan) => plan.kind), [
      LoanReminderKind.oneDay,
      LoanReminderKind.oneHour,
      LoanReminderKind.due,
      LoanReminderKind.overdueDaily,
    ]);
    expect(plans.every((plan) => plan.loanId == 'own-active'), isTrue);
    expect(plans.last.repeatsDaily, isTrue);
    expect(plans.last.scheduledAt.isAfter(dueAt), isTrue);
  });

  test('administrator receives reminders for all active loans', () {
    const administrator = LocalAccount(
      uid: 'admin-1',
      name: 'Administrator',
      email: 'admin@example.com',
      role: 'admin',
    );
    final plans = LoanReminderPlanner.build(
      account: administrator,
      loans: [
        _loan(
          'student-loan',
          'student-1',
          'active',
          now.add(const Duration(days: 3)),
        ),
        _loan(
          'lecturer-loan',
          'lecturer-1',
          'active',
          now.add(const Duration(days: 4)),
        ),
      ],
      enabled: true,
      now: now,
    );

    expect(plans.map((plan) => plan.loanId).toSet(), {
      'student-loan',
      'lecturer-loan',
    });
  });

  test('disabled notifications produce no scheduled reminders', () {
    final plans = LoanReminderPlanner.build(
      account: student,
      loans: [
        _loan(
          'own-active',
          student.uid,
          'active',
          now.add(const Duration(days: 2)),
        ),
      ],
      enabled: false,
      now: now,
    );

    expect(plans, isEmpty);
  });
}

LoanRecord _loan(String id, String uid, String status, DateTime dueAt) {
  return LoanRecord(
    id: id,
    uid: uid,
    itemId: 'item-$id',
    itemName: 'Proyektor',
    itemCode: 'PRJ-01',
    borrowerName: 'Peminjam',
    nim: '',
    prodi: '',
    startedAt: nowForLoan,
    dueAt: dueAt,
    createdAt: nowForLoan,
    returnedAt: null,
    status: status,
    note: '',
  );
}

final nowForLoan = DateTime.utc(2026, 11, 30);
