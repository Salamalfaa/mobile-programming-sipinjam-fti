import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _passwordRecoveryRequestedAtKey = 'auth.passwordRecoveryRequestedAt';
const inventoryConditionStatuses = [
  'baik',
  'perlu_diperiksa',
  'perlu_perbaikan',
];

String inventoryConditionLabel(String status) => switch (status) {
  'perlu_diperiksa' => 'Perlu diperiksa',
  'perlu_perbaikan' => 'Perlu perbaikan',
  _ => 'Baik',
};

String _dateOnly(DateTime value) =>
    '${value.year.toString().padLeft(4, '0')}-'
    '${value.month.toString().padLeft(2, '0')}-'
    '${value.day.toString().padLeft(2, '0')}';

class InventoryRecord {
  const InventoryRecord({
    required this.id,
    required this.emoji,
    required this.name,
    required this.code,
    required this.category,
    this.conditionStatus = 'baik',
    required this.total,
    required this.available,
    required this.durationMinutes,
    required this.returnNote,
    required this.active,
    this.imageUrl = '',
  });

  final String id;
  final String emoji;
  final String name;
  final String code;
  final String category;
  final String conditionStatus;
  final int total;
  final int available;
  final int durationMinutes;
  final String returnNote;
  final bool active;
  final String imageUrl;

  factory InventoryRecord.fromDocument(Map<String, dynamic> data) {
    return InventoryRecord(
      id: data['id'] as String? ?? '',
      emoji: data['emoji'] as String? ?? '📦',
      name: data['name'] as String? ?? '',
      code: data['code'] as String? ?? '',
      category: data['category'] as String? ?? 'Umum',
      conditionStatus: data['condition_status'] as String? ?? 'baik',
      total: (data['total'] as num?)?.toInt() ?? 0,
      available: (data['available'] as num?)?.toInt() ?? 0,
      durationMinutes: (data['duration_minutes'] as num?)?.toInt() ?? 60,
      returnNote: data['return_note'] as String? ?? '',
      active: data['active'] as bool? ?? true,
      imageUrl: data['image_url'] as String? ?? '',
    );
  }
}

class LoanRecord {
  const LoanRecord({
    required this.id,
    required this.uid,
    required this.itemId,
    required this.itemName,
    required this.itemCode,
    required this.borrowerName,
    this.borrowerRole = 'mhs',
    required this.nim,
    required this.prodi,
    this.nidn = '',
    this.nip = '',
    required this.startedAt,
    required this.dueAt,
    required this.createdAt,
    required this.returnedAt,
    this.requestedUseDate,
    this.requestedReturnDate,
    this.returnedConditionStatus,
    this.returnInspectionNote = '',
    required this.status,
    required this.note,
  });

  final String id;
  final String uid;
  final String itemId;
  final String itemName;
  final String itemCode;
  final String borrowerName;
  final String borrowerRole;
  final String nim;
  final String prodi;
  final String nidn;
  final String nip;
  final DateTime? startedAt;
  final DateTime? dueAt;
  final DateTime? createdAt;
  final DateTime? returnedAt;
  final DateTime? requestedUseDate;
  final DateTime? requestedReturnDate;
  final String? returnedConditionStatus;
  final String returnInspectionNote;
  final String status;
  final String note;

  factory LoanRecord.fromDocument(Map<String, dynamic> data) {
    DateTime? dateOf(Object? value) =>
        value is String ? DateTime.tryParse(value) : null;
    return LoanRecord(
      id: data['id'] as String? ?? '',
      uid: data['user_id'] as String? ?? '',
      itemId: data['item_id'] as String? ?? '',
      itemName: data['item_name'] as String? ?? 'Barang',
      itemCode: data['item_code'] as String? ?? '',
      borrowerName: data['borrower_name'] as String? ?? '',
      borrowerRole: data['borrower_role'] as String? ?? 'mhs',
      nim: data['nim'] as String? ?? '',
      prodi: data['prodi'] as String? ?? '',
      nidn: data['nidn'] as String? ?? '',
      nip: data['nip'] as String? ?? '',
      startedAt: dateOf(data['started_at']),
      dueAt: dateOf(data['due_at']),
      createdAt: dateOf(data['created_at']),
      returnedAt: dateOf(data['returned_at']),
      requestedUseDate: dateOf(data['requested_use_date']),
      requestedReturnDate: dateOf(data['requested_return_date']),
      returnedConditionStatus: data['returned_condition_status'] as String?,
      returnInspectionNote: data['return_inspection_note'] as String? ?? '',
      status: data['status'] as String? ?? 'active',
      note: data['note'] as String? ?? '',
    );
  }
}

class LocalAccount {
  const LocalAccount({
    required this.uid,
    required this.name,
    required this.email,
    required this.role,
    this.nidn = '',
    this.nip = '',
    this.schoolEmail = '',
    this.schoolEmailVerified = false,
    this.isActive = true,
    this.deactivationReason = '',
    this.lastSeenAt,
    this.photoPath = '',
    this.githubUsername = '',
    this.activationNoticePending = false,
  });

  final String uid;
  final String name;
  final String email;
  final String role;
  final String nidn;
  final String nip;
  final String schoolEmail;
  final bool schoolEmailVerified;
  final bool isActive;
  final String deactivationReason;
  final DateTime? lastSeenAt;
  final String photoPath;
  final String githubUsername;
  final bool activationNoticePending;

  factory LocalAccount.fromProfile(
    String uid,
    Map<String, dynamic> data,
    String email,
  ) {
    final role = data['role'];
    if (role != 'admin' && role != 'mhs' && role != 'dosen') {
      throw StateError('Role akun tidak valid. Hubungi administrator.');
    }
    return LocalAccount(
      uid: uid,
      name: data['name'] as String? ?? email,
      email: email,
      role: role as String,
      nidn: data['nidn'] as String? ?? '',
      nip: data['nip'] as String? ?? '',
      schoolEmail: data['school_email'] as String? ?? '',
      schoolEmailVerified: data['school_email_verified'] as bool? ?? false,
      isActive: data['is_active'] as bool? ?? true,
      deactivationReason: data['deactivation_reason'] as String? ?? '',
      lastSeenAt: DateTime.tryParse(data['last_seen_at'] as String? ?? ''),
      photoPath: data['photo_path'] as String? ?? '',
      githubUsername: data['github_username'] as String? ?? '',
      activationNoticePending:
          data['activation_notice_pending'] as bool? ?? false,
    );
  }
}

class AccountStatus {
  const AccountStatus({required this.isActive, this.deactivationReason = ''});

  final bool isActive;
  final String deactivationReason;

  @override
  bool operator ==(Object other) =>
      other is AccountStatus &&
      other.isActive == isActive &&
      other.deactivationReason == deactivationReason;

  @override
  int get hashCode => Object.hash(isActive, deactivationReason);
}

class StudentProfileOption {
  const StudentProfileOption({
    required this.id,
    required this.kind,
    required this.value,
    required this.isActive,
  });

  final String id;
  final String kind;
  final String value;
  final bool isActive;

  factory StudentProfileOption.fromDocument(Map<String, dynamic> data) =>
      StudentProfileOption(
        id: data['id'] as String,
        kind: data['kind'] as String,
        value: data['value'] as String,
        isActive: data['is_active'] as bool? ?? true,
      );
}

class RegistrationRequiresVerification implements Exception {
  const RegistrationRequiresVerification(this.message);

  final String message;

  @override
  String toString() => message;
}

abstract interface class AccountBackend {
  Future<LocalAccount?> currentAccount();
  Future<bool> restorePendingPasswordRecovery();
  Future<bool> handlePasswordRecoveryLink(Uri uri);
  Stream<void> watchAuthState();
  Future<LocalAccount> signIn(String email, String password, String role);
  Future<LocalAccount> registerStudent(
    String email,
    String password,
    String name,
  );
  Future<LocalAccount?> signInWithGithub();
  Future<LocalAccount?> signInWithGoogle();
  Future<void> sendPasswordReset(String email);
  Future<void> updatePassword(String password);
  Stream<void> watchPasswordRecovery();
  Future<void> signOut();
  Future<LocalAccount> provisionAccount({
    required String email,
    required String password,
    required String name,
    required String role,
  });
  Stream<List<LocalAccount>> watchProfiles();
  Future<void> recordPresence();
  Future<void> setAccountActive(String uid, bool active, {String reason = ''});
  Stream<AccountStatus> watchAccountStatus(String uid);
  Future<bool> consumeActivationNotice();
  Future<Map<String, List<StudentProfileOption>>> loadStudentProfileOptions();
  Future<void> saveStudentProfileOption({
    String? id,
    required String kind,
    required String value,
  });
  Future<void> deactivateStudentProfileOption(String id);
  Future<void> updateStudentAcademicProfile({
    required String uid,
    required String prodi,
    required String angkatan,
    required String kelas,
  });
  Future<void> updateLecturerIdentifiers({
    required String uid,
    required String nidn,
    required String nip,
  });
  Future<String?> deleteManagedAccount(String uid);
  Stream<List<InventoryRecord>> watchInventory();
  Future<void> createInventory(InventoryRecord item);
  Future<void> updateInventory(InventoryRecord item);
  Future<void> deactivateInventory(String itemId);
  Future<String> uploadInventoryImage(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  });
  Future<void> deleteInventoryImage(String imageUrl);
  Future<String> getInventoryQrToken(String itemId);
  Future<void> requestLoan(
    InventoryRecord item,
    String qrToken, {
    required DateTime useDate,
    required DateTime returnDate,
  });
  Stream<List<LoanRecord>> watchLoans(LocalAccount account);
  Future<void> markLoanReturned(
    String loanId, {
    required String conditionStatus,
    required String inspectionNote,
  });
  Future<void> deleteLoanRecord(String loanId);
  Future<void> updateLoanNote(String loanId, String note);
  Future<String> approveLoan(String loanId);
  Future<String> getLoanQrToken(String loanId);
  Future<void> confirmLoanQr(String token);
  Future<void> rejectLoan(String loanId);
  Future<Map<String, dynamic>> loadProfile(String uid);
  Future<void> saveDisplayPreferences(
    String uid,
    Map<String, dynamic> preferences,
  );
  Future<void> saveProfile(String uid, Map<String, dynamic> fields);
  Future<bool> hasVerifiedSchoolEmail(String uid);
  Stream<bool> watchVerifiedSchoolEmail(String uid);
  Future<void> requestSchoolEmailVerification(String email);
  Future<String> uploadProfileImage(String uid, String kind, Uint8List bytes);
  Future<void> deleteProfileImage(String path);
  Future<Uint8List?> loadProfileImage(String path);
}

class SupabaseAccountBackend implements AccountBackend {
  SupabaseAccountBackend({SupabaseClient? client, this.accountLoader})
    : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;
  final Future<LocalAccount> Function(User user)? accountLoader;
  @override
  Future<LocalAccount?> currentAccount() async {
    final user = _client.auth.currentUser;
    return user == null ? null : _loadAccount(user);
  }

  @override
  Future<LocalAccount> signIn(
    String email,
    String password,
    String role,
  ) async {
    final response = await _client.auth.signInWithPassword(
      email: email,
      password: password,
    );
    final user = response.user;
    if (user == null) throw StateError('Supabase tidak mengembalikan akun.');
    final account = await _loadAccount(user);
    if (account.role != role) {
      await _client.auth.signOut();
      throw StateError('Akun tidak memiliki akses sebagai role yang dipilih.');
    }
    await _clearPendingPasswordRecovery();
    return account;
  }

  @override
  Future<LocalAccount> registerStudent(
    String email,
    String password,
    String name,
  ) async {
    final response = await _client.auth.signUp(
      email: email,
      password: password,
      data: {'name': name},
    );
    final user = response.user;
    if (user == null) throw StateError('Supabase tidak mengembalikan akun.');
    if (response.session == null) {
      throw const RegistrationRequiresVerification(
        'Akun berhasil dibuat. Periksa email untuk verifikasi, lalu login.',
      );
    }
    return _loadAccount(user);
  }

  @override
  Future<LocalAccount?> signInWithGithub() =>
      _signInWithOAuth(OAuthProvider.github, 'GitHub');

  @override
  Future<LocalAccount?> signInWithGoogle() =>
      _signInWithOAuth(OAuthProvider.google, 'Google');

  Future<LocalAccount?> _signInWithOAuth(
    OAuthProvider provider,
    String providerName,
  ) async {
    final currentUser = _client.auth.currentUser;
    if (currentUser != null) {
      final account = await _loadAccount(currentUser);
      await _clearPendingPasswordRecovery();
      return account;
    }

    final redirectTo = kIsWeb
        ? Uri.base.origin
        : 'com.jamilalfaris.sipinjamfti://login-callback/';

    if (kIsWeb) {
      final opened = await _client.auth.signInWithOAuth(
        provider,
        redirectTo: redirectTo,
      );
      if (!opened) throw StateError('Login $providerName tidak dapat dimulai.');
      return null;
    }

    final signedIn = Completer<LocalAccount>();

    final authSubscription = _client.auth.onAuthStateChange.listen((state) {
      if (state.session != null && !signedIn.isCompleted) {
        _loadAccount(state.session!.user)
            .then((account) {
              if (!signedIn.isCompleted) signedIn.complete(account);
            })
            .catchError((err) {
              if (!signedIn.isCompleted) signedIn.completeError(err);
            });
      }
    });

    final checkTimer = Timer.periodic(const Duration(milliseconds: 500), (
      timer,
    ) {
      final user = _client.auth.currentUser;
      if (user != null && !signedIn.isCompleted) {
        _loadAccount(user)
            .then((account) {
              if (!signedIn.isCompleted) signedIn.complete(account);
            })
            .catchError((err) {
              if (!signedIn.isCompleted) signedIn.completeError(err);
            });
        timer.cancel();
      }
    });

    try {
      final opened = await _client.auth.signInWithOAuth(
        provider,
        redirectTo: redirectTo,
      );
      if (!opened) throw StateError('Login $providerName tidak dapat dimulai.');

      try {
        final account = await signedIn.future.timeout(
          const Duration(minutes: 2),
        );
        checkTimer.cancel();
        return account;
      } on TimeoutException {
        checkTimer.cancel();
        final lastUser = _client.auth.currentUser;
        if (lastUser != null) {
          return await _loadAccount(lastUser);
        }
        throw StateError('Waktu login $providerName habis. Silakan coba lagi.');
      }
    } finally {
      checkTimer.cancel();
      await authSubscription.cancel();
    }
  }

  String get _passwordRecoveryRedirectTo =>
      'com.jamilalfaris.sipinjamfti://login-callback/?type=recovery';

  @override
  Future<void> sendPasswordReset(String email) async {
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setInt(
      _passwordRecoveryRequestedAtKey,
      DateTime.now().millisecondsSinceEpoch,
    );
    if (!saved) {
      throw StateError(
        'Status reset kata sandi gagal disimpan pada perangkat.',
      );
    }
    try {
      await _client.auth.resetPasswordForEmail(
        email,
        redirectTo: _passwordRecoveryRedirectTo,
      );
    } catch (_) {
      await preferences.remove(_passwordRecoveryRequestedAtKey);
      rethrow;
    }
  }

  @override
  Future<bool> restorePendingPasswordRecovery() async {
    final preferences = await SharedPreferences.getInstance();
    final requestedAt = preferences.getInt(_passwordRecoveryRequestedAtKey);
    final requestIsRecent =
        requestedAt != null &&
        DateTime.now().millisecondsSinceEpoch - requestedAt >= 0 &&
        DateTime.now().millisecondsSinceEpoch - requestedAt <=
            const Duration(days: 1).inMilliseconds;
    if (requestedAt != null && !requestIsRecent) {
      await preferences.remove(_passwordRecoveryRequestedAtKey);
    }

    final currentSession = _client.auth.currentSession;
    if (currentSession == null) return false;

    if (requestIsRecent) {
      await preferences.remove(_passwordRecoveryRequestedAtKey);
      return true;
    }

    if (kIsWeb && _isPasswordRecoveryCallback(Uri.base)) {
      return true;
    }
    return false;
  }

  @override
  Future<bool> handlePasswordRecoveryLink(Uri uri) async {
    if (uri.scheme != 'com.jamilalfaris.sipinjamfti' ||
        uri.host != 'login-callback' ||
        uri.queryParameters['type'] != 'recovery') {
      return false;
    }

    // Supabase Flutter handles PKCE callback codes from ConfirmationURL itself.
    if (uri.queryParameters.containsKey('code')) return false;

    final tokenHash = uri.queryParameters['token_hash'];
    if (tokenHash == null || tokenHash.isEmpty) {
      throw const FormatException('Tautan reset tidak memiliki token.');
    }

    final response = await _client.auth.verifyOTP(
      tokenHash: tokenHash,
      type: OtpType.recovery,
    );
    if (response.session == null) {
      throw StateError('Supabase tidak membuat sesi pemulihan kata sandi.');
    }
    return true;
  }

  bool _isPasswordRecoveryCallback(Uri uri) {
    if (uri.queryParameters['type'] == 'recovery') return true;
    if (uri.fragment.isEmpty) return false;
    try {
      return Uri.splitQueryString(uri.fragment)['type'] == 'recovery';
    } on FormatException {
      return false;
    }
  }

  Future<void> _clearPendingPasswordRecovery() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_passwordRecoveryRequestedAtKey);
  }

  @override
  Future<void> updatePassword(String password) async {
    await _client.auth.updateUser(UserAttributes(password: password));
    await _clearPendingPasswordRecovery();
  }

  @override
  Stream<void> watchAuthState() => _client.auth.onAuthStateChange.map((_) {});

  @override
  Stream<void> watchPasswordRecovery() => _client.auth.onAuthStateChange
      .where((state) => state.event == AuthChangeEvent.passwordRecovery)
      .map((_) {});

  @override
  Future<void> signOut() async {
    await _client.auth.signOut();
    await _clearPendingPasswordRecovery();
  }

  @override
  Future<LocalAccount> provisionAccount({
    required String email,
    required String password,
    required String name,
    required String role,
  }) async {
    final response = await _client.functions.invoke(
      'provision-account',
      body: {'email': email, 'password': password, 'name': name, 'role': role},
    );
    final data = Map<String, dynamic>.from(response.data as Map);
    return LocalAccount(
      uid: data['uid'] as String,
      email: data['email'] as String,
      name: data['name'] as String,
      role: data['role'] as String,
    );
  }

  @override
  Stream<List<LocalAccount>> watchProfiles() => _client
      .from('profiles')
      .stream(primaryKey: ['id'])
      .map(
        (rows) =>
            rows
                .map(
                  (row) => LocalAccount.fromProfile(
                    row['id'] as String,
                    row,
                    row['email'] as String? ?? '',
                  ),
                )
                .toList()
              ..sort((a, b) => a.name.compareTo(b.name)),
      );

  @override
  Future<void> recordPresence() async {
    await _client.rpc('record_my_presence');
  }

  @override
  Future<void> setAccountActive(
    String uid,
    bool active, {
    String reason = '',
  }) async {
    await _client.rpc(
      'set_profile_active',
      params: {
        'p_profile_id': uid,
        'p_active': active,
        'p_reason': reason.trim(),
      },
    );
  }

  @override
  Stream<AccountStatus> watchAccountStatus(String uid) =>
      _client.from('profiles').stream(primaryKey: ['id']).map((rows) {
        final row = rows.where((row) => row['id'] == uid).firstOrNull;
        if (row == null) throw StateError('Profil akun tidak ditemukan.');
        return AccountStatus(
          isActive: row['is_active'] as bool? ?? true,
          deactivationReason: row['deactivation_reason'] as String? ?? '',
        );
      }).distinct();

  @override
  Future<bool> consumeActivationNotice() async {
    final result = await _client.rpc('consume_activation_notice');
    return result as bool? ?? false;
  }

  @override
  Future<Map<String, List<StudentProfileOption>>>
  loadStudentProfileOptions() async {
    final rows = await _client
        .from('student_profile_options')
        .select('id, kind, value, is_active')
        .order('kind')
        .order('value');
    final result = <String, List<StudentProfileOption>>{
      'prodi': [],
      'angkatan': [],
      'kelas': [],
    };
    for (final row in rows) {
      final option = StudentProfileOption.fromDocument(row);
      result[option.kind]?.add(option);
    }
    return result;
  }

  @override
  Future<void> saveStudentProfileOption({
    String? id,
    required String kind,
    required String value,
  }) async {
    final normalized = value.trim();
    if (normalized.isEmpty) {
      throw ArgumentError('Nilai opsi tidak boleh kosong.');
    }
    final payload = <String, dynamic>{
      'kind': kind,
      'value': normalized,
      'is_active': true,
    };
    if (id != null) payload['id'] = id;
    await _client.from('student_profile_options').upsert(payload);
  }

  @override
  Future<void> deactivateStudentProfileOption(String id) async {
    await _client
        .from('student_profile_options')
        .update({'is_active': false})
        .eq('id', id);
  }

  @override
  Future<void> updateStudentAcademicProfile({
    required String uid,
    required String prodi,
    required String angkatan,
    required String kelas,
  }) async {
    await _client.rpc(
      'admin_update_student_academics',
      params: {
        'p_student_id': uid,
        'p_prodi': prodi,
        'p_angkatan': angkatan,
        'p_kelas': kelas,
      },
    );
  }

  @override
  Future<void> updateLecturerIdentifiers({
    required String uid,
    required String nidn,
    required String nip,
  }) async {
    await _client.rpc(
      'admin_update_lecturer_identifiers',
      params: {
        'p_lecturer_id': uid,
        'p_nidn': nidn.trim(),
        'p_nip': nip.trim(),
      },
    );
  }

  @override
  Future<String?> deleteManagedAccount(String uid) async {
    late final FunctionResponse response;
    try {
      response = await _client.functions.invoke(
        'delete-student-account',
        body: {'userId': uid},
      );
    } on FunctionException catch (error) {
      final details = error.details;
      if (details is Map && details['error'] is String) {
        throw StateError(details['error'] as String);
      }
      rethrow;
    }
    final data = response.data;
    if (data is Map && data['warning'] is String) {
      return data['warning'] as String;
    }
    return null;
  }

  @override
  Stream<List<InventoryRecord>> watchInventory() => _client
      .from('inventory_items')
      .stream(primaryKey: ['id'])
      .map(
        (rows) =>
            rows
                .where((row) => row['active'] == true)
                .map(InventoryRecord.fromDocument)
                .toList()
              ..sort((a, b) => a.name.compareTo(b.name)),
      );

  @override
  Future<void> createInventory(InventoryRecord item) async {
    await _client.rpc(
      'save_inventory_item',
      params: {
        'p_id': null,
        'p_emoji': item.emoji,
        'p_name': item.name,
        'p_code': item.code,
        'p_category': item.category,
        'p_condition_status': item.conditionStatus,
        'p_total': item.total,
        'p_duration_minutes': item.durationMinutes,
        'p_return_note': item.returnNote,
        'p_image_url': item.imageUrl,
      },
    );
  }

  @override
  Future<void> updateInventory(InventoryRecord item) async {
    await _client.rpc(
      'save_inventory_item',
      params: {
        'p_id': item.id,
        'p_emoji': item.emoji,
        'p_name': item.name,
        'p_code': item.code,
        'p_category': item.category,
        'p_condition_status': item.conditionStatus,
        'p_total': item.total,
        'p_duration_minutes': item.durationMinutes,
        'p_return_note': item.returnNote,
        'p_image_url': item.imageUrl,
      },
    );
  }

  @override
  Future<void> deactivateInventory(String itemId) async {
    final activeLoans = await _client
        .from('loans')
        .select('id')
        .eq('item_id', itemId)
        .inFilter('status', ['pending', 'approved', 'active'])
        .limit(1);
    if (activeLoans.isNotEmpty) {
      throw StateError('Barang masih dipinjam dan tidak dapat dinonaktifkan.');
    }
    await _client
        .from('inventory_items')
        .update({'active': false})
        .eq('id', itemId);
  }

  @override
  Future<String> uploadInventoryImage(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) async {
    if (bytes.length >= 5 * 1024 * 1024) {
      throw ArgumentError('Ukuran gambar harus kurang dari 5 MB.');
    }
    const extensions = {
      'image/jpeg': 'jpg',
      'image/png': 'png',
      'image/webp': 'webp',
    };
    final extension = extensions[contentType];
    if (extension == null) {
      throw ArgumentError('Format gambar inventaris tidak didukung.');
    }
    final path =
        'inventory/${DateTime.now().microsecondsSinceEpoch}.$extension';
    await _client.storage
        .from('inventory-images')
        .uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: false),
        );
    return _client.storage.from('inventory-images').getPublicUrl(path);
  }

  @override
  Future<void> deleteInventoryImage(String imageUrl) async {
    final uri = Uri.tryParse(imageUrl);
    if (uri == null) return;
    const marker = '/storage/v1/object/public/inventory-images/';
    final index = uri.path.indexOf(marker);
    if (index < 0) return;
    final path = uri.path.substring(index + marker.length);
    if (path.isNotEmpty) {
      await _client.storage.from('inventory-images').remove([path]);
    }
  }

  @override
  Future<String> getInventoryQrToken(String itemId) async {
    final token = await _client.rpc(
      'get_inventory_qr_token',
      params: {'p_item_id': itemId},
    );
    return token as String;
  }

  @override
  Future<void> requestLoan(
    InventoryRecord item,
    String qrToken, {
    required DateTime useDate,
    required DateTime returnDate,
  }) async {
    await _client.rpc(
      'request_loan',
      params: {
        'p_item_id': item.id,
        'p_qr_token': qrToken,
        'p_use_date': _dateOnly(useDate),
        'p_return_date': _dateOnly(returnDate),
      },
    );
  }

  @override
  Stream<List<LoanRecord>> watchLoans(LocalAccount account) {
    // Row-level security scopes student rows; avoiding a Realtime column
    // filter keeps subscriptions working when the deployed schema cache lags.
    final stream = _client.from('loans').stream(primaryKey: ['id']);
    return stream.map(
      (rows) => rows.map(LoanRecord.fromDocument).toList()
        ..sort(
          (a, b) => (b.startedAt ?? DateTime(1970)).compareTo(
            a.startedAt ?? DateTime(1970),
          ),
        ),
    );
  }

  @override
  Future<void> markLoanReturned(
    String loanId, {
    required String conditionStatus,
    required String inspectionNote,
  }) async {
    await _client.rpc(
      'mark_loan_returned',
      params: {
        'p_loan_id': loanId,
        'p_condition_status': conditionStatus,
        'p_inspection_note': inspectionNote,
      },
    );
  }

  @override
  Future<void> deleteLoanRecord(String loanId) async {
    await _client.rpc('delete_loan_record', params: {'p_loan_id': loanId});
  }

  @override
  Future<void> updateLoanNote(String loanId, String note) async {
    await _client.rpc(
      'set_loan_note',
      params: {'p_loan_id': loanId, 'p_note': note},
    );
  }

  @override
  Future<String> approveLoan(String loanId) async {
    final token = await _client.rpc(
      'approve_loan',
      params: {'p_loan_id': loanId},
    );
    return token as String;
  }

  @override
  Future<String> getLoanQrToken(String loanId) async {
    final token = await _client.rpc(
      'get_loan_qr_token',
      params: {'p_loan_id': loanId},
    );
    return token as String;
  }

  @override
  Future<void> confirmLoanQr(String token) async {
    await _client.rpc('confirm_loan_qr', params: {'p_token': token});
  }

  @override
  Future<void> rejectLoan(String loanId) async {
    await _client.rpc('reject_loan', params: {'p_loan_id': loanId});
  }

  @override
  Future<Map<String, dynamic>> loadProfile(String uid) async {
    final row = await _client
        .from('profiles')
        .select()
        .eq('id', uid)
        .maybeSingle();
    if (row == null) throw StateError('Profil tidak ditemukan.');
    return {
      ...row,
      'photoUrl': row['photo_path'] as String? ?? '',
      'ktmUrl': row['ktm_path'] as String? ?? '',
      'nidn': row['nidn'] as String? ?? '',
      'nip': row['nip'] as String? ?? '',
    };
  }

  @override
  Future<void> saveDisplayPreferences(
    String uid,
    Map<String, dynamic> preferences,
  ) async {
    if (_client.auth.currentUser?.id != uid) {
      throw StateError('Preferensi hanya dapat disimpan oleh pemilik akun.');
    }
    await _client.rpc(
      'save_display_preferences',
      params: {'p_preferences': preferences},
    );
  }

  @override
  Future<bool> hasVerifiedSchoolEmail(String uid) async {
    final row = await _client
        .from('profiles')
        .select('school_email_verified')
        .eq('id', uid)
        .maybeSingle();
    if (row == null) throw StateError('Profil tidak ditemukan.');
    return row['school_email_verified'] as bool? ?? false;
  }

  @override
  Stream<bool> watchVerifiedSchoolEmail(String uid) =>
      _client.from('profiles').stream(primaryKey: ['id']).map((rows) {
        final row = rows.where((row) => row['id'] == uid).firstOrNull;
        if (row == null) throw StateError('Profil tidak ditemukan.');
        return row['school_email_verified'] as bool? ?? false;
      }).distinct();

  @override
  Future<void> requestSchoolEmailVerification(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@mhs\.unhasy\.ac\.id$').hasMatch(normalizedEmail)) {
      throw ArgumentError(
        'Gunakan email mahasiswa resmi berdomain @mhs.unhasy.ac.id.',
      );
    }

    if (_client.auth.currentUser == null) {
      throw StateError('Silakan masuk kembali untuk melanjutkan.');
    }

    try {
      await _client.rpc(
        'request_school_email_verification',
        params: {'p_email': normalizedEmail},
      );
      await _client.auth.signInWithOtp(
        email: normalizedEmail,
        shouldCreateUser: true,
        data: {'school_email_verification': true},
      );
    } catch (error) {
      try {
        await _client.rpc('cancel_school_email_verification');
      } catch (cleanupError) {
        throw StateError(
          'Permintaan verifikasi email gagal: $error. Permintaan tertunda '
          'juga gagal dibersihkan: $cleanupError',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> saveProfile(String uid, Map<String, dynamic> fields) async {
    final payload = <String, dynamic>{};
    const columns = {
      'name': 'name',
      'nidn': 'nidn',
      'nip': 'nip',
      'nim': 'nim',
      'prodi': 'prodi',
      'angkatan': 'angkatan',
      'kelas': 'kelas',
      'alamat': 'alamat',
      'photoUrl': 'photo_path',
      'ktmUrl': 'ktm_path',
    };
    for (final entry in columns.entries) {
      if (fields.containsKey(entry.key)) {
        payload[entry.value] = fields[entry.key];
      }
    }
    if (payload.isEmpty) return;

    final updatedProfiles = await _client
        .from('profiles')
        .update(payload)
        .eq('id', uid)
        .select('id');
    if (updatedProfiles.isEmpty) {
      throw StateError(
        'Profil tidak diperbarui. Pastikan profil masih ada, sesi masih aktif, '
        'dan migrasi izin profil terbaru sudah diterapkan di Supabase.',
      );
    }
  }

  @override
  Future<String> uploadProfileImage(
    String uid,
    String kind,
    Uint8List bytes,
  ) async {
    if (kind != 'photo' && kind != 'ktm') {
      throw ArgumentError.value(
        kind,
        'kind',
        'Jenis gambar profil tidak valid.',
      );
    }
    if (bytes.length >= 5 * 1024 * 1024) {
      throw ArgumentError('Ukuran gambar harus kurang dari 5 MB.');
    }
    final path = '$uid/${kind}_${DateTime.now().microsecondsSinceEpoch}.jpg';
    await _client.storage
        .from('student-documents')
        .uploadBinary(
          path,
          bytes,
          fileOptions: const FileOptions(
            contentType: 'image/jpeg',
            upsert: true,
          ),
        );
    return path;
  }

  @override
  Future<void> deleteProfileImage(String path) async {
    if (path.isEmpty) return;
    await _client.storage.from('student-documents').remove([path]);
  }

  @override
  Future<Uint8List?> loadProfileImage(String path) async {
    if (path.isEmpty) return null;
    return _client.storage.from('student-documents').download(path);
  }

  Future<LocalAccount> _loadAccount(User user) async {
    final profileLoader = accountLoader;
    if (profileLoader != null) return profileLoader(user);

    final row = await _client
        .from('profiles')
        .select(
          'name, role, school_email, school_email_verified, is_active, '
          'deactivation_reason, github_username, activation_notice_pending',
        )
        .eq('id', user.id)
        .maybeSingle();
    if (row == null) {
      throw StateError(
        'Profil akun tidak ditemukan. Jalankan migrasi Supabase terbaru, '
        'lalu coba masuk kembali.',
      );
    }
    final role = row['role'];
    if (role != 'admin' && role != 'mhs' && role != 'dosen') {
      throw StateError('Role akun tidak valid. Hubungi administrator.');
    }

    final String name = (row['name'] as String?)?.isNotEmpty == true
        ? row['name'] as String
        : (user.userMetadata?['name'] as String?)?.isNotEmpty == true
        ? user.userMetadata!['name'] as String
        : (user.userMetadata?['full_name'] as String?)?.isNotEmpty == true
        ? user.userMetadata!['full_name'] as String
        : (user.userMetadata?['user_name'] as String?)?.isNotEmpty == true
        ? user.userMetadata!['user_name'] as String
        : (user.userMetadata?['preferred_username'] as String?)?.isNotEmpty ==
              true
        ? user.userMetadata!['preferred_username'] as String
        : user.email ?? 'Pengguna';

    final metadata = user.userMetadata ?? const <String, dynamic>{};
    final githubUsername =
        [
          row['github_username'],
          metadata['user_name'],
          metadata['preferred_username'],
        ].whereType<String>().firstWhere(
          (candidate) => candidate.trim().isNotEmpty,
          orElse: () => '',
        );
    return LocalAccount(
      uid: user.id,
      name: name,
      email: user.email ?? '',
      role: role as String,
      nidn: row['nidn'] as String? ?? '',
      nip: row['nip'] as String? ?? '',
      schoolEmail: row['school_email'] as String? ?? '',
      schoolEmailVerified: row['school_email_verified'] as bool? ?? false,
      isActive: row['is_active'] as bool? ?? true,
      deactivationReason: row['deactivation_reason'] as String? ?? '',
      githubUsername: githubUsername,
      activationNoticePending:
          row['activation_notice_pending'] as bool? ?? false,
    );
  }
}

const _configuredLaravelApiBaseUrl = String.fromEnvironment('LARAVEL_API_URL');

String? validateLaravelApiBaseUrl(String value, {required bool requireHttps}) {
  final uri = Uri.tryParse(value);
  if (uri == null ||
      !uri.hasAuthority ||
      uri.host.isEmpty ||
      uri.userInfo.isNotEmpty ||
      uri.hasQuery ||
      uri.hasFragment) {
    return 'URL Laravel API tidak valid. Gunakan URL dasar seperti '
        'https://api.domain-anda.id/api/v1.';
  }
  if (requireHttps && uri.scheme != 'https') {
    return 'Build rilis yang menggunakan Laravel API harus memakai HTTPS. '
        'Gunakan --dart-define=LARAVEL_API_URL=https://domain-anda/api/v1.';
  }
  if (!const ['http', 'https'].contains(uri.scheme)) {
    return 'URL Laravel API harus menggunakan HTTP atau HTTPS.';
  }
  final pathSegments = uri.pathSegments
      .where((segment) => segment.isNotEmpty)
      .toList(growable: false);
  if (pathSegments.length < 2 ||
      pathSegments[pathSegments.length - 2] != 'api' ||
      pathSegments.last != 'v1') {
    return 'URL Laravel API harus diakhiri dengan /api/v1.';
  }
  return null;
}

String get laravelApiBaseUrl {
  if (_configuredLaravelApiBaseUrl.isNotEmpty) {
    return _configuredLaravelApiBaseUrl;
  }
  if (!kDebugMode) return '';

  final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : '127.0.0.1';
  return 'http://$host:8000/api/v1';
}

/// REST client for the Laravel API. The Supabase access token is sent as a
/// bearer token; the Supabase service-role key is never used by Flutter.
class LaravelApiClient {
  LaravelApiClient({
    required String baseUrl,
    required this.accessToken,
    http.Client? client,
  }) : _baseUri = Uri.parse(baseUrl.endsWith('/') ? baseUrl : '$baseUrl/'),
       _client = client ?? _sharedClient;

  static final http.Client _sharedClient = http.Client();

  final Uri _baseUri;
  final String? Function() accessToken;
  final http.Client _client;

  Future<dynamic> get(String path) => _send('GET', path);

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) =>
      _send('POST', path, body);

  Future<dynamic> put(String path, [Map<String, dynamic>? body]) =>
      _send('PUT', path, body);

  Future<dynamic> patch(String path, [Map<String, dynamic>? body]) =>
      _send('PATCH', path, body);

  Future<dynamic> delete(String path) => _send('DELETE', path);

  Future<dynamic> _send(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final headers = <String, String>{'Accept': 'application/json'};
    final token = accessToken();
    if (token != null && token.isNotEmpty) {
      headers['Authorization'] = 'Bearer $token';
    }
    if (body != null) headers['Content-Type'] = 'application/json';

    late final http.Response response;
    try {
      final request = http.Request(method, _baseUri.resolve(path))
        ..headers.addAll(headers);
      if (body != null) request.body = jsonEncode(body);
      response = await _client
          .send(request)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw StateError('Koneksi ke Laravel API melewati batas waktu.');
    } on http.ClientException catch (error) {
      throw StateError('Laravel API tidak dapat dihubungi: ${error.message}');
    }

    dynamic decoded;
    if (response.body.trim().isNotEmpty) {
      try {
        decoded = jsonDecode(response.body);
      } on FormatException {
        decoded = response.body;
      }
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      var message = 'Permintaan ke Laravel API gagal (${response.statusCode}).';
      if (decoded is Map) {
        final errors = decoded['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          if (first is List && first.isNotEmpty) {
            message = first.first.toString();
          }
        } else if (decoded['message'] is String) {
          message = decoded['message'] as String;
        }
      }
      throw StateError(message);
    }
    if (decoded is Map && decoded.containsKey('data')) return decoded['data'];
    return decoded;
  }
}

/// Keeps Supabase Auth and Storage for the existing sign-in and image flows,
/// while routing application records through the Laravel REST API.
class LaravelAccountBackend implements AccountBackend {
  LaravelAccountBackend({
    String? apiBaseUrl,
    SupabaseAccountBackend? identity,
  }) {
    final api = LaravelApiClient(
      baseUrl: apiBaseUrl ?? laravelApiBaseUrl,
      accessToken: () =>
          Supabase.instance.client.auth.currentSession?.accessToken,
    );
    _api = api;
    _identity =
        identity ??
        SupabaseAccountBackend(
          accountLoader: (user) async {
            final row = Map<String, dynamic>.from(await api.get('me') as Map);
            return LocalAccount.fromProfile(user.id, row, user.email ?? '');
          },
        );
  }

  late final SupabaseAccountBackend _identity;
  late final LaravelApiClient _api;

  Stream<T> _poll<T>(Future<T> Function() load) async* {
    const pollInterval = Duration(seconds: 5);
    var retryDelay = pollInterval;
    while (true) {
      try {
        yield await load();
        retryDelay = pollInterval;
      } catch (error, stackTrace) {
        yield* Stream<T>.error(error, stackTrace);
        retryDelay = Duration(
          seconds: retryDelay.inSeconds >= 30 ? 60 : retryDelay.inSeconds * 2,
        );
      }
      await Future<void>.delayed(retryDelay);
    }
  }

  Map<String, dynamic> _map(dynamic value) =>
      Map<String, dynamic>.from(value as Map);

  List<dynamic> _list(dynamic value) => value as List<dynamic>;

  @override
  Future<LocalAccount?> currentAccount() => _identity.currentAccount();

  @override
  Future<bool> restorePendingPasswordRecovery() =>
      _identity.restorePendingPasswordRecovery();

  @override
  Future<bool> handlePasswordRecoveryLink(Uri uri) =>
      _identity.handlePasswordRecoveryLink(uri);

  @override
  Stream<void> watchAuthState() => _identity.watchAuthState();

  @override
  Future<LocalAccount> signIn(
    String email,
    String password,
    String role,
  ) async {
    return _identity.signIn(email, password, role);
  }

  @override
  Future<LocalAccount> registerStudent(
    String email,
    String password,
    String name,
  ) async {
    return _identity.registerStudent(email, password, name);
  }

  @override
  Future<LocalAccount?> signInWithGithub() => _identity.signInWithGithub();

  @override
  Future<LocalAccount?> signInWithGoogle() => _identity.signInWithGoogle();

  @override
  Future<void> sendPasswordReset(String email) =>
      _identity.sendPasswordReset(email);

  @override
  Future<void> updatePassword(String password) =>
      _identity.updatePassword(password);

  @override
  Stream<void> watchPasswordRecovery() => _identity.watchPasswordRecovery();

  @override
  Future<void> signOut() => _identity.signOut();

  @override
  Future<LocalAccount> provisionAccount({
    required String email,
    required String password,
    required String name,
    required String role,
  }) => _identity.provisionAccount(
    email: email,
    password: password,
    name: name,
    role: role,
  );

  @override
  Stream<List<LocalAccount>> watchProfiles() => _poll(() async {
    final rows = _list(await _api.get('profiles'));
    return rows.map((value) {
      final row = _map(value);
      return LocalAccount.fromProfile(
        row['id'] as String,
        row,
        row['email'] as String? ?? '',
      );
    }).toList()..sort((a, b) => a.name.compareTo(b.name));
  });

  @override
  Future<void> recordPresence() async {
    await _api.post('presence');
  }

  @override
  Future<void> setAccountActive(
    String uid,
    bool active, {
    String reason = '',
  }) async {
    await _api.put('accounts/$uid/active', {
      'active': active,
      'reason': reason.trim(),
    });
  }

  @override
  Stream<AccountStatus> watchAccountStatus(String uid) => _poll(() async {
    final status = _map(await _api.get('profiles/$uid/active'));
    return AccountStatus(
      isActive: status['active'] as bool,
      deactivationReason: status['deactivation_reason'] as String? ?? '',
    );
  }).distinct();

  @override
  Future<bool> consumeActivationNotice() async =>
      await _api.post('activation-notice/consume') as bool;

  @override
  Future<Map<String, List<StudentProfileOption>>>
  loadStudentProfileOptions() async {
    final options = <String, List<StudentProfileOption>>{
      'prodi': [],
      'angkatan': [],
      'kelas': [],
    };
    for (final value in _list(await _api.get('profile-options'))) {
      final option = StudentProfileOption.fromDocument(_map(value));
      options[option.kind]?.add(option);
    }
    return options;
  }

  @override
  Future<void> saveStudentProfileOption({
    String? id,
    required String kind,
    required String value,
  }) async {
    await _api.post('profile-options', {
      'id': ?id,
      'kind': kind,
      'value': value.trim(),
    });
  }

  @override
  Future<void> deactivateStudentProfileOption(String id) async {
    await _api.delete('profile-options/$id');
  }

  @override
  Future<void> updateStudentAcademicProfile({
    required String uid,
    required String prodi,
    required String angkatan,
    required String kelas,
  }) async {
    await _api.put('profiles/$uid/academics', {
      'prodi': prodi,
      'angkatan': angkatan,
      'kelas': kelas,
    });
  }

  @override
  Future<void> updateLecturerIdentifiers({
    required String uid,
    required String nidn,
    required String nip,
  }) async {
    await _api.put('profiles/$uid/lecturer-identifiers', {
      'nidn': nidn.trim(),
      'nip': nip.trim(),
    });
  }

  @override
  Future<String?> deleteManagedAccount(String uid) =>
      _identity.deleteManagedAccount(uid);

  @override
  Stream<List<InventoryRecord>> watchInventory() => _poll(() async {
    final rows = _list(await _api.get('inventory'));
    return rows
        .map((value) => InventoryRecord.fromDocument(_map(value)))
        .toList()
      ..sort((a, b) => a.name.compareTo(b.name));
  });

  Map<String, dynamic> _inventoryPayload(InventoryRecord item) => {
    'emoji': item.emoji,
    'name': item.name,
    'code': item.code,
    'category': item.category,
    'condition_status': item.conditionStatus,
    'total': item.total,
    'duration_minutes': item.durationMinutes,
    'return_note': item.returnNote,
    'image_url': item.imageUrl,
  };

  @override
  Future<void> createInventory(InventoryRecord item) async {
    await _api.post('inventory', _inventoryPayload(item));
  }

  @override
  Future<void> updateInventory(InventoryRecord item) async {
    await _api.put('inventory/${item.id}', _inventoryPayload(item));
  }

  @override
  Future<void> deactivateInventory(String itemId) async {
    await _api.delete('inventory/$itemId');
  }

  @override
  Future<String> uploadInventoryImage(
    Uint8List bytes, {
    String contentType = 'image/jpeg',
  }) => _identity.uploadInventoryImage(bytes, contentType: contentType);

  @override
  Future<void> deleteInventoryImage(String imageUrl) =>
      _identity.deleteInventoryImage(imageUrl);

  @override
  Future<String> getInventoryQrToken(String itemId) async =>
      await _api.get('inventory/$itemId/qr') as String;

  @override
  Future<void> requestLoan(
    InventoryRecord item,
    String qrToken, {
    required DateTime useDate,
    required DateTime returnDate,
  }) async {
    await _api.post('loans', {
      'item_id': item.id,
      'qr_token': qrToken,
      'use_date': _dateOnly(useDate),
      'return_date': _dateOnly(returnDate),
    });
  }

  @override
  Stream<List<LoanRecord>> watchLoans(LocalAccount account) => _poll(() async {
    final rows = _list(await _api.get('loans'));
    return rows.map((value) => LoanRecord.fromDocument(_map(value))).toList()
      ..sort(
        (a, b) => (b.startedAt ?? DateTime(1970)).compareTo(
          a.startedAt ?? DateTime(1970),
        ),
      );
  });

  @override
  Future<void> markLoanReturned(
    String loanId, {
    required String conditionStatus,
    required String inspectionNote,
  }) async {
    await _api.patch('loans/$loanId/returned', {
      'condition_status': conditionStatus,
      'inspection_note': inspectionNote,
    });
  }

  @override
  Future<void> deleteLoanRecord(String loanId) async {
    await _api.delete('loans/$loanId');
  }

  @override
  Future<void> updateLoanNote(String loanId, String note) async {
    await _api.patch('loans/$loanId/note', {'note': note});
  }

  @override
  Future<String> approveLoan(String loanId) async =>
      await _api.post('loans/$loanId/approve') as String;

  @override
  Future<String> getLoanQrToken(String loanId) async =>
      await _api.get('loans/$loanId/qr') as String;

  @override
  Future<void> confirmLoanQr(String token) async {
    await _api.post('loans/confirm-qr', {'token': token});
  }

  @override
  Future<void> rejectLoan(String loanId) async {
    await _api.post('loans/$loanId/reject');
  }

  @override
  Future<Map<String, dynamic>> loadProfile(String uid) async {
    final row = _map(await _api.get('profiles/$uid'));
    return {
      ...row,
      'photoUrl': row['photo_path'] as String? ?? '',
      'ktmUrl': row['ktm_path'] as String? ?? '',
      'nidn': row['nidn'] as String? ?? '',
      'nip': row['nip'] as String? ?? '',
    };
  }

  @override
  Future<void> saveDisplayPreferences(
    String uid,
    Map<String, dynamic> preferences,
  ) async {
    await _api.put('profiles/$uid/preferences', {'preferences': preferences});
  }

  @override
  Future<void> saveProfile(String uid, Map<String, dynamic> fields) async {
    const columns = {
      'name': 'name',
      'nidn': 'nidn',
      'nip': 'nip',
      'nim': 'nim',
      'prodi': 'prodi',
      'angkatan': 'angkatan',
      'kelas': 'kelas',
      'alamat': 'alamat',
      'photoUrl': 'photo_path',
      'ktmUrl': 'ktm_path',
    };
    final payload = <String, dynamic>{};
    for (final entry in columns.entries) {
      if (fields.containsKey(entry.key)) {
        payload[entry.value] = fields[entry.key];
      }
    }
    if (payload.isNotEmpty) await _api.put('profiles/$uid', payload);
  }

  @override
  Future<bool> hasVerifiedSchoolEmail(String uid) async {
    final profile = await _api.get('profiles/$uid') as Map;
    return profile['school_email_verified'] as bool? ?? false;
  }

  @override
  Stream<bool> watchVerifiedSchoolEmail(String uid) =>
      _poll(() => hasVerifiedSchoolEmail(uid)).distinct();

  @override
  Future<void> requestSchoolEmailVerification(String email) async {
    final normalized = email.trim().toLowerCase();
    if (!RegExp(r'^[^@\s]+@mhs\.unhasy\.ac\.id$').hasMatch(normalized)) {
      throw ArgumentError(
        'Gunakan email mahasiswa resmi berdomain @mhs.unhasy.ac.id.',
      );
    }
    await _api.post('me/school-email-verification', {'email': normalized});
    try {
      await Supabase.instance.client.auth.signInWithOtp(
        email: normalized,
        shouldCreateUser: true,
        data: {'school_email_verification': true},
      );
    } catch (_) {
      await _api.delete('me/school-email-verification');
      rethrow;
    }
  }

  @override
  Future<String> uploadProfileImage(String uid, String kind, Uint8List bytes) =>
      _identity.uploadProfileImage(uid, kind, bytes);

  @override
  Future<void> deleteProfileImage(String path) =>
      _identity.deleteProfileImage(path);

  @override
  Future<Uint8List?> loadProfileImage(String path) =>
      _identity.loadProfileImage(path);
}
