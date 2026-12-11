class NotificationPreferencesModel {
  final bool examAlerts;
  final bool eventReminders;
  final bool placementUpdates;
  final bool clubUpdates;
  final bool pushEnabled;
  final bool emailDigest;

  const NotificationPreferencesModel({
    this.examAlerts = true,
    this.eventReminders = true,
    this.placementUpdates = true,
    this.clubUpdates = true,
    this.pushEnabled = true,
    this.emailDigest = false,
  });

  factory NotificationPreferencesModel.fromJson(Map<String, dynamic> json) {
    return NotificationPreferencesModel(
      examAlerts: json['exam_alerts'] as bool? ?? true,
      eventReminders: json['event_reminders'] as bool? ?? true,
      placementUpdates: json['placement_updates'] as bool? ?? true,
      clubUpdates: json['club_updates'] as bool? ?? true,
      pushEnabled: json['push_enabled'] as bool? ?? true,
      emailDigest: json['email_digest'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'exam_alerts': examAlerts,
        'event_reminders': eventReminders,
        'placement_updates': placementUpdates,
        'club_updates': clubUpdates,
        'push_enabled': pushEnabled,
        'email_digest': emailDigest,
      };

  NotificationPreferencesModel copyWith({
    bool? examAlerts,
    bool? eventReminders,
    bool? placementUpdates,
    bool? clubUpdates,
    bool? pushEnabled,
    bool? emailDigest,
  }) {
    return NotificationPreferencesModel(
      examAlerts: examAlerts ?? this.examAlerts,
      eventReminders: eventReminders ?? this.eventReminders,
      placementUpdates: placementUpdates ?? this.placementUpdates,
      clubUpdates: clubUpdates ?? this.clubUpdates,
      pushEnabled: pushEnabled ?? this.pushEnabled,
      emailDigest: emailDigest ?? this.emailDigest,
    );
  }
}

class UserModel {
  final String id;
  final String email;
  final String fullName;
  final String? studentId;
  final String? employeeId;
  final String department;
  final String? yearSemester;
  final String? phone;
  final String? avatarUrl;
  final String? bio;
  final String role;
  final bool isActive;
  final bool isEmailVerified;
  final bool isStudentIdVerified;
  final NotificationPreferencesModel preferences;

  const UserModel({
    required this.id,
    required this.email,
    required this.fullName,
    this.studentId,
    this.employeeId,
    required this.department,
    this.yearSemester,
    this.phone,
    this.avatarUrl,
    this.bio,
    required this.role,
    this.isActive = true,
    this.isEmailVerified = true,
    this.isStudentIdVerified = true,
    this.preferences = const NotificationPreferencesModel(),
  });

  bool get isStudent => role == 'student';
  bool get isFaculty => role == 'faculty';
  bool get isAdmin => role == 'admin';
  bool get canManageEvents => isFaculty || isAdmin;

  String get displayId => studentId ?? employeeId ?? 'KPRIT';

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: json['id'] as String,
      email: json['email'] as String,
      fullName: json['full_name'] as String,
      studentId: json['student_id'] as String?,
      employeeId: json['employee_id'] as String?,
      department: json['department'] as String? ?? 'CSE',
      yearSemester: json['year_semester'] as String?,
      phone: json['phone'] as String?,
      avatarUrl: json['avatar_url'] as String?,
      bio: json['bio'] as String?,
      role: json['role'] as String? ?? 'student',
      isActive: json['is_active'] as bool? ?? true,
      isEmailVerified: json['is_email_verified'] as bool? ?? false,
      isStudentIdVerified: json['is_student_id_verified'] as bool? ?? false,
      preferences: json['preferences'] is Map<String, dynamic>
          ? NotificationPreferencesModel.fromJson(json['preferences'] as Map<String, dynamic>)
          : const NotificationPreferencesModel(),
    );
  }
}

class EventModel {
  final String id;
  final String title;
  final String description;
  final String category;
  final String venue;
  final String organizerName;
  final String? coordinatorInfo;
  final String? bannerUrl;
  final DateTime startAt;
  final DateTime endAt;
  final int maxSeats;
  final int registeredCount;
  final String status;
  final bool isFeatured;
  final String createdById;
  final bool isRegistered;
  final bool isSaved;
  final String? myPassCode;

  const EventModel({
    required this.id,
    required this.title,
    required this.description,
    required this.category,
    required this.venue,
    required this.organizerName,
    this.coordinatorInfo,
    this.bannerUrl,
    required this.startAt,
    required this.endAt,
    required this.maxSeats,
    required this.registeredCount,
    required this.status,
    required this.isFeatured,
    required this.createdById,
    required this.isRegistered,
    required this.isSaved,
    this.myPassCode,
  });

  factory EventModel.fromJson(Map<String, dynamic> json) {
    return EventModel(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String,
      category: json['category'] as String,
      venue: json['venue'] as String,
      organizerName: json['organizer_name'] as String,
      coordinatorInfo: json['coordinator_info'] as String?,
      bannerUrl: json['banner_url'] as String?,
      startAt: DateTime.parse(json['start_at'] as String).toLocal(),
      endAt: DateTime.parse(json['end_at'] as String).toLocal(),
      maxSeats: json['max_seats'] as int? ?? 200,
      registeredCount: json['registered_count'] as int? ?? 0,
      status: json['status'] as String? ?? 'open',
      isFeatured: json['is_featured'] as bool? ?? false,
      createdById: json['created_by_id'] as String? ?? '',
      isRegistered: json['is_registered'] as bool? ?? false,
      isSaved: json['is_saved'] as bool? ?? false,
      myPassCode: json['my_pass_code'] as String?,
    );
  }
}

class AnnouncementModel {
  final String id;
  final String title;
  final String content;
  final String topic;
  final String priority;
  final String issuerName;
  final String moderationStatus;
  final bool isPinned;
  final String authorId;
  final bool isSaved;
  final DateTime publishedAt;

  const AnnouncementModel({
    required this.id,
    required this.title,
    required this.content,
    required this.topic,
    required this.priority,
    required this.issuerName,
    required this.moderationStatus,
    required this.isPinned,
    required this.authorId,
    required this.isSaved,
    required this.publishedAt,
  });

  factory AnnouncementModel.fromJson(Map<String, dynamic> json) {
    return AnnouncementModel(
      id: json['id'] as String,
      title: json['title'] as String,
      content: json['content'] as String,
      topic: json['topic'] as String? ?? 'Academic',
      priority: json['priority'] as String? ?? 'general',
      issuerName: json['issuer_name'] as String? ?? 'KPRIT',
      moderationStatus: json['moderation_status'] as String? ?? 'approved',
      isPinned: json['is_pinned'] as bool? ?? false,
      authorId: json['author_id'] as String? ?? '',
      isSaved: json['is_saved'] as bool? ?? false,
      publishedAt: DateTime.parse(json['published_at'] as String).toLocal(),
    );
  }
}

class CalendarEntryModel {
  final String id;
  final String title;
  final String? description;
  final String entryType;
  final DateTime startAt;
  final DateTime? endAt;
  final bool isAllDay;
  final String? location;
  final String? linkedEventId;

  const CalendarEntryModel({
    required this.id,
    required this.title,
    this.description,
    required this.entryType,
    required this.startAt,
    this.endAt,
    this.isAllDay = false,
    this.location,
    this.linkedEventId,
  });

  factory CalendarEntryModel.fromJson(Map<String, dynamic> json) {
    return CalendarEntryModel(
      id: json['id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      entryType: json['entry_type'] as String? ?? 'academic',
      startAt: DateTime.parse(json['start_at'] as String).toLocal(),
      endAt: json['end_at'] != null ? DateTime.parse(json['end_at'] as String).toLocal() : null,
      isAllDay: json['is_all_day'] as bool? ?? false,
      location: json['location'] as String?,
      linkedEventId: json['linked_event_id'] as String?,
    );
  }
}

class ClubModel {
  final String id;
  final String name;
  final String shortCode;
  final String description;
  final String category;
  final String department;
  final String coordinatorName;
  final String? meetingSchedule;
  final bool isVerified;
  final int memberCount;
  final bool isMember;

  const ClubModel({
    required this.id,
    required this.name,
    required this.shortCode,
    required this.description,
    required this.category,
    required this.department,
    required this.coordinatorName,
    this.meetingSchedule,
    required this.isVerified,
    required this.memberCount,
    required this.isMember,
  });

  factory ClubModel.fromJson(Map<String, dynamic> json) {
    return ClubModel(
      id: json['id'] as String,
      name: json['name'] as String,
      shortCode: json['short_code'] as String,
      description: json['description'] as String,
      category: json['category'] as String? ?? 'Technical',
      department: json['department'] as String? ?? 'CSE',
      coordinatorName: json['coordinator_name'] as String? ?? '',
      meetingSchedule: json['meeting_schedule'] as String?,
      isVerified: json['is_verified'] as bool? ?? true,
      memberCount: json['member_count'] as int? ?? 0,
      isMember: json['is_member'] as bool? ?? false,
    );
  }
}

class SubmissionModel {
  final String id;
  final String studentId;
  final String? studentName;
  final String? studentRollNo;
  final String title;
  final String submissionType;
  final String category;
  final String description;
  final String? proposedVenue;
  final String status;
  final String? reviewComment;
  final DateTime createdAt;

  const SubmissionModel({
    required this.id,
    required this.studentId,
    this.studentName,
    this.studentRollNo,
    required this.title,
    required this.submissionType,
    required this.category,
    required this.description,
    this.proposedVenue,
    required this.status,
    this.reviewComment,
    required this.createdAt,
  });

  factory SubmissionModel.fromJson(Map<String, dynamic> json) {
    return SubmissionModel(
      id: json['id'] as String,
      studentId: json['student_id'] as String,
      studentName: json['student_name'] as String?,
      studentRollNo: json['student_roll_no'] as String?,
      title: json['title'] as String,
      submissionType: json['submission_type'] as String,
      category: json['category'] as String? ?? 'Technical',
      description: json['description'] as String,
      proposedVenue: json['proposed_venue'] as String?,
      status: json['status'] as String? ?? 'pending',
      reviewComment: json['review_comment'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}

class NotificationModel {
  final String id;
  final String title;
  final String body;
  final String category;
  final String priority;
  final bool isRead;
  final DateTime createdAt;

  const NotificationModel({
    required this.id,
    required this.title,
    required this.body,
    required this.category,
    required this.priority,
    required this.isRead,
    required this.createdAt,
  });

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id'] as String,
      title: json['title'] as String,
      body: json['body'] as String,
      category: json['category'] as String? ?? 'academic',
      priority: json['priority'] as String? ?? 'normal',
      isRead: json['is_read'] as bool? ?? false,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}

class SessionModel {
  final String id;
  final String deviceInfo;
  final String? ipAddress;
  final DateTime createdAt;
  final DateTime lastUsedAt;
  final bool isCurrent;

  const SessionModel({
    required this.id,
    required this.deviceInfo,
    this.ipAddress,
    required this.createdAt,
    required this.lastUsedAt,
    required this.isCurrent,
  });

  factory SessionModel.fromJson(Map<String, dynamic> json) {
    return SessionModel(
      id: json['id'] as String,
      deviceInfo: json['device_info'] as String? ?? 'Client',
      ipAddress: json['ip_address'] as String?,
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
      lastUsedAt: DateTime.parse(json['last_used_at'] as String).toLocal(),
      isCurrent: json['is_current'] as bool? ?? false,
    );
  }
}

class AuditLogModel {
  final String id;
  final String? actorEmail;
  final String? actorRole;
  final String action;
  final String targetType;
  final String? targetId;
  final String? detailsJson;
  final String status;
  final DateTime createdAt;

  const AuditLogModel({
    required this.id,
    this.actorEmail,
    this.actorRole,
    required this.action,
    required this.targetType,
    this.targetId,
    this.detailsJson,
    required this.status,
    required this.createdAt,
  });

  factory AuditLogModel.fromJson(Map<String, dynamic> json) {
    return AuditLogModel(
      id: json['id'] as String,
      actorEmail: json['actor_email'] as String?,
      actorRole: json['actor_role'] as String?,
      action: json['action'] as String,
      targetType: json['target_type'] as String,
      targetId: json['target_id'] as String?,
      detailsJson: json['details_json'] as String?,
      status: json['status'] as String? ?? 'success',
      createdAt: DateTime.parse(json['created_at'] as String).toLocal(),
    );
  }
}
