// Data shapes returned by the Laravel API (same as frontend/src/lib/types.ts).

double _num(dynamic v) {
  if (v == null) return 0;
  if (v is num) return v.toDouble();
  return double.tryParse('$v') ?? 0;
}

double? _numOrNull(dynamic v) => v == null ? null : _num(v);
String? _str(dynamic v) => v?.toString();
int _int(dynamic v) => v is int ? v : int.tryParse('$v') ?? 0;

class User {
  User(this.json);
  final Map<String, dynamic> json;
  String get id => '${json['id']}';
  String get firstName => _str(json['first_name']) ?? '';
  String get lastName => _str(json['last_name']) ?? '';
  String get fullName => _str(json['full_name']) ?? '$firstName $lastName';
  String get phone => _str(json['phone']) ?? '';
  String? get email => _str(json['email']);
  String? get birthDate => _str(json['birth_date']);
  String? get idDocumentType => _str(json['id_document_type']);
  String? get avatarUrl => _str(json['avatar_url']);
  String? get locale => _str(json['locale']);
  String? get sensitiveOpsLockedUntil {
    final v = _str(json['sensitive_ops_locked_until']);
    if (v == null) return null;
    final d = DateTime.tryParse(v);
    if (d != null && d.isBefore(DateTime.now())) return null;
    return v;
  }

  String get createdAt => _str(json['created_at']) ?? '';
}

class SavingsTransaction {
  SavingsTransaction(this.json);
  final Map<String, dynamic> json;
  String get reference => '${json['reference']}';
  String get type => '${json['type']}';
  bool get isDeposit => type == 'deposit';
  double get amount => _num(json['amount']);
  double get fee => _num(json['fee']);
  String get currency => _str(json['currency']) ?? 'XAF';
  String get msisdn => _str(json['msisdn']) ?? '';
  String get status => '${json['status']}';
  bool get isAuto => json['is_auto'] == true;
  double? get balanceAfter => _numOrNull(json['balance_after']);
  String? get failureReason => _str(json['failure_reason']);
  String? get failureMessage => _str(json['failure_message']);
  String get createdAt => _str(json['created_at']) ?? '';
}

class SavingsAccount {
  SavingsAccount(this.json);
  final Map<String, dynamic> json;
  String get id => '${json['id']}';
  String get name => _str(json['name']) ?? '';
  String get type => '${json['type']}';
  bool get isBloquee => type == 'bloquee';
  double get balance => _num(json['balance']);
  String get currency => _str(json['currency']) ?? 'XAF';
  double? get goalAmount {
    final g = _numOrNull(json['goal_amount']);
    return (g == null || g == 0) ? null : g;
  }

  double get progressPercent => _num(json['progress_percent']);
  String? get unlockDate => _str(json['unlock_date']);
  bool get isLocked => json['is_locked'] == true;
  bool get canWithdraw => json['can_withdraw'] == true;
  Map<String, dynamic> get _auto => (json['auto_deposit'] as Map?)?.cast<String, dynamic>() ?? const {};
  bool get autoEnabled => _auto['enabled'] == true;
  double? get autoAmount => _numOrNull(_auto['amount']);
  int? get autoDay => _auto['day'] == null ? null : _int(_auto['day']);
  String? get autoNextOn => _str(_auto['next_on']);
  bool get isActive => json['status'] == 'active';
  List<SavingsTransaction> get transactions =>
      ((json['transactions'] as List?) ?? const []).map((e) => SavingsTransaction((e as Map).cast<String, dynamic>())).toList();
}

class Transfer {
  Transfer(this.json);
  final Map<String, dynamic> json;
  String get reference => '${json['reference']}';
  String get recipientPhone => _str(json['recipient_phone']) ?? '';
  String? get recipientName => _str(json['recipient_name']);
  String get senderPhone => _str(json['sender_phone']) ?? '';
  double get amount => _num(json['amount']);
  double get fee => _num(json['fee']);
  double get total => _num(json['total']);
  String get currency => _str(json['currency']) ?? 'XAF';
  String? get note => _str(json['note']);
  String get status => '${json['status']}';
  int get attempts => _int(json['disbursement_attempts']);
  String get createdAt => _str(json['created_at']) ?? '';
  List<Map<String, dynamic>> get refunds => ((json['refunds'] as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();

  static const finalStatuses = ['successful', 'failed', 'expired', 'refunded', 'refund_failed'];
  bool get isFinal => finalStatuses.contains(status);
}

class TransferPreview {
  TransferPreview(this.json);
  final Map<String, dynamic> json;
  String get recipientPhone => _str(json['recipient_phone']) ?? '';
  String? get recipientName => _str(json['recipient_name']);
  bool get isMyWalletUser => json['is_mywallet_user'] == true;
  double get amount => _num(json['amount']);
  double get fee => _num(json['fee']);
  double get total => _num(json['total']);
  String get currency => _str(json['currency']) ?? 'XAF';
}

class RecipientLookup {
  RecipientLookup(this.json);
  final Map<String, dynamic> json;
  String get momoStatus => '${json['momo_status']}';
  String? get name => _str(json['name']);
  bool get isMyWalletUser => json['is_mywallet_user'] == true;
}

class RecentRecipient {
  RecentRecipient(this.json);
  final Map<String, dynamic> json;
  String get phone => _str(json['phone']) ?? '';
  String? get name => _str(json['name']);
}

class HistoryItem {
  HistoryItem(this.json);
  final Map<String, dynamic> json;
  String get reference => '${json['reference']}';
  String get type => '${json['type']}';
  String get label => _str(json['label']) ?? '';
  double get amount => _num(json['amount']);
  String get currency => _str(json['currency']) ?? 'XAF';
  String get status => '${json['status']}';
  String get createdAt => _str(json['created_at']) ?? '';
  bool get isTransfer => type == 'transfer_out' || type == 'transfer_in';
}

class HomeData {
  HomeData(this.json);
  final Map<String, dynamic> json;
  User get user => User((json['user'] as Map).cast<String, dynamic>());
  double get savingsTotal => _num(json['savings_total']);
  String get currency => _str(json['currency']) ?? 'XAF';
  List<SavingsAccount> get savings => ((json['savings'] as List?) ?? const []).map((e) => SavingsAccount((e as Map).cast<String, dynamic>())).toList();
  int get pendingOperations => _int(json['pending_operations']);
  int get unreadNotifications => _int(json['unread_notifications']);
  List<HistoryItem> get recent => ((json['recent'] as List?) ?? const []).map((e) => HistoryItem((e as Map).cast<String, dynamic>())).toList();
}

class DeviceSession {
  DeviceSession(this.json);
  final Map<String, dynamic> json;
  int get id => _int(json['id']);
  String get name => _str(json['name']) ?? '';
  String? get lastUsedAt => _str(json['last_used_at']);
  bool get current => json['current'] == true;
}

/// Unwraps {data: ...} envelopes.
Map<String, dynamic> dataOf(dynamic res) {
  if (res is Map && res['data'] is Map) return (res['data'] as Map).cast<String, dynamic>();
  return (res as Map).cast<String, dynamic>();
}

List<Map<String, dynamic>> listOf(dynamic res) {
  final l = res is Map ? res['data'] : res;
  return ((l as List?) ?? const []).map((e) => (e as Map).cast<String, dynamic>()).toList();
}

class AppNotification {
  AppNotification(this.json);
  final Map<String, dynamic> json;
  int get id => _int(json['id']);
  String get type => _str(json['type']) ?? '';
  String get category => _str(json['category']) ?? 'operations';
  String get icon => _str(json['icon']) ?? 'bell';
  String get tone => _str(json['tone']) ?? 'info';
  String get title => _str(json['title']) ?? '';
  String get body => _str(json['body']) ?? '';
  String? get reference => _str(json['reference']);
  bool get read => json['read'] == true;
  String? get createdAt => _str(json['created_at']);
}
