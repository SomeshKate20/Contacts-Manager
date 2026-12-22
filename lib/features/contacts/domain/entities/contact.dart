enum ContactSyncStatus { synced, pending, failed }

enum OutboxOperation { create, update, delete }

class Contact {
  const Contact({
    required this.localId,
    required this.serverId,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.avatar,
    required this.syncStatus,
    required this.isDeleted,
    required this.updatedAt,
  });

  final String localId;
  final int? serverId;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String? avatar;
  final ContactSyncStatus syncStatus;
  final bool isDeleted;
  final DateTime updatedAt;

  String get fullName => '$firstName $lastName'.trim();

  factory Contact.fromJson(Map<String, dynamic> json) {
    return Contact(
      localId: json['localId'] as String,
      serverId: json['serverId'] as int?,
      firstName: json['firstName'] as String,
      lastName: json['lastName'] as String,
      email: json['email'] as String,
      phone: json['phone'] as String,
      avatar: json['avatar'] as String?,
      syncStatus: ContactSyncStatus.values.byName(json['syncStatus'] as String),
      isDeleted: json['isDeleted'] as bool,
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }

  Contact copyWith({
    int? serverId,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    Object? avatar = _unset,
    ContactSyncStatus? syncStatus,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return Contact(
      localId: localId,
      serverId: serverId ?? this.serverId,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatar: avatar == _unset ? this.avatar : avatar as String?,
      syncStatus: syncStatus ?? this.syncStatus,
      isDeleted: isDeleted ?? this.isDeleted,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'localId': localId,
    'serverId': serverId,
    'firstName': firstName,
    'lastName': lastName,
    'email': email,
    'phone': phone,
    'avatar': avatar,
    'syncStatus': syncStatus.name,
    'isDeleted': isDeleted,
    'updatedAt': updatedAt.toIso8601String(),
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is Contact &&
          localId == other.localId &&
          serverId == other.serverId &&
          firstName == other.firstName &&
          lastName == other.lastName &&
          email == other.email &&
          phone == other.phone &&
          avatar == other.avatar &&
          syncStatus == other.syncStatus &&
          isDeleted == other.isDeleted &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode => Object.hash(
    localId,
    serverId,
    firstName,
    lastName,
    email,
    phone,
    avatar,
    syncStatus,
    isDeleted,
    updatedAt,
  );
}

class ContactDraft {
  const ContactDraft({
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.avatar,
  });

  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String? avatar;
}

class OutboxEntry {
  const OutboxEntry({
    required this.id,
    required this.contactLocalId,
    required this.operation,
    required this.payload,
    required this.attempts,
    required this.nextAttemptAt,
    required this.lastError,
  });

  final String id;
  final String contactLocalId;
  final OutboxOperation operation;
  final String payload;
  final int attempts;
  final DateTime nextAttemptAt;
  final String? lastError;

  OutboxEntry copyWith({
    String? id,
    String? contactLocalId,
    OutboxOperation? operation,
    String? payload,
    int? attempts,
    DateTime? nextAttemptAt,
    Object? lastError = _unset,
  }) {
    return OutboxEntry(
      id: id ?? this.id,
      contactLocalId: contactLocalId ?? this.contactLocalId,
      operation: operation ?? this.operation,
      payload: payload ?? this.payload,
      attempts: attempts ?? this.attempts,
      nextAttemptAt: nextAttemptAt ?? this.nextAttemptAt,
      lastError: lastError == _unset ? this.lastError : lastError as String?,
    );
  }
}

const _unset = Object();
