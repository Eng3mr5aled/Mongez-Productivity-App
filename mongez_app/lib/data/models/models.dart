import 'dart:convert';

enum DeviceRole { laptop, tablet, phone }

enum FocusPhase { focus, shortBreak, longBreak }

enum FocusSoundscape { off, brownNoise, softRain, deepDrone }

class PairedDevice {
  const PairedDevice({
    required this.id,
    required this.name,
    required this.role,
    required this.platform,
    required this.host,
    required this.port,
    required this.sharedSecret,
    this.batteryLevel = -1,
    this.isCharging = false,
    this.isDndActive = false,
    this.isOnline = false,
    required this.lastSeenAt,
  });

  final String id;
  final String name;
  final DeviceRole role;
  final String platform; // 'windows' | 'android'
  final String host;
  final int port;
  final String sharedSecret;
  final int batteryLevel;
  final bool isCharging;
  final bool isDndActive;
  final bool isOnline;
  final DateTime lastSeenAt;

  PairedDevice copyWith({
    String? name,
    DeviceRole? role,
    String? host,
    int? port,
    String? sharedSecret,
    int? batteryLevel,
    bool? isCharging,
    bool? isDndActive,
    bool? isOnline,
    DateTime? lastSeenAt,
  }) {
    return PairedDevice(
      id: id,
      name: name ?? this.name,
      role: role ?? this.role,
      platform: platform,
      host: host ?? this.host,
      port: port ?? this.port,
      sharedSecret: sharedSecret ?? this.sharedSecret,
      batteryLevel: batteryLevel ?? this.batteryLevel,
      isCharging: isCharging ?? this.isCharging,
      isDndActive: isDndActive ?? this.isDndActive,
      isOnline: isOnline ?? this.isOnline,
      lastSeenAt: lastSeenAt ?? this.lastSeenAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'role': role.name,
        'platform': platform,
        'host': host,
        'port': port,
        'shared_secret': sharedSecret,
        'battery_level': batteryLevel,
        'is_charging': isCharging ? 1 : 0,
        'is_dnd_active': isDndActive ? 1 : 0,
        'last_seen_at': lastSeenAt.millisecondsSinceEpoch,
      };

  factory PairedDevice.fromMap(Map<String, dynamic> m) => PairedDevice(
        id: m['id'] as String,
        name: m['name'] as String,
        role: DeviceRole.values.firstWhere(
          (e) => e.name == m['role'],
          orElse: () => DeviceRole.phone,
        ),
        platform: (m['platform'] as String?) ?? 'android',
        host: (m['host'] as String?) ?? '',
        port: (m['port'] as int?) ?? 45892,
        sharedSecret: (m['shared_secret'] as String?) ?? '',
        batteryLevel: (m['battery_level'] as int?) ?? -1,
        isCharging: (m['is_charging'] as int? ?? 0) == 1,
        isDndActive: (m['is_dnd_active'] as int? ?? 0) == 1,
        lastSeenAt: DateTime.fromMillisecondsSinceEpoch(
          (m['last_seen_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

class SubtaskItem {
  const SubtaskItem({
    required this.id,
    required this.taskId,
    required this.title,
    this.isDone = false,
    this.sortOrder = 0,
  });

  final String id;
  final String taskId;
  final String title;
  final bool isDone;
  final int sortOrder;

  SubtaskItem copyWith({String? title, bool? isDone, int? sortOrder}) =>
      SubtaskItem(
        id: id,
        taskId: taskId,
        title: title ?? this.title,
        isDone: isDone ?? this.isDone,
        sortOrder: sortOrder ?? this.sortOrder,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'task_id': taskId,
        'title': title,
        'is_done': isDone ? 1 : 0,
        'sort_order': sortOrder,
      };

  factory SubtaskItem.fromMap(Map<String, dynamic> m) => SubtaskItem(
        id: m['id'] as String,
        taskId: m['task_id'] as String,
        title: m['title'] as String,
        isDone: (m['is_done'] as int? ?? 0) == 1,
        sortOrder: (m['sort_order'] as int?) ?? 0,
      );
}

class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    this.notesMd = '',
    this.tag = '#CSE',
    this.priority = 1, // 0=P0, 1=P1, 2=P2, 3=P3
    this.estPomodoros = 2,
    this.donePomodoros = 0,
    this.isCompleted = false,
    this.timeSlot = '',
    this.recurrenceRule = '', // '' | 'daily' | 'weekdays' | 'weekly'
    this.subtasks = const [],
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String notesMd;
  final String tag;
  final int priority;
  final int estPomodoros;
  final int donePomodoros;
  final bool isCompleted;
  final String timeSlot; // e.g. '10:00 - 11:30'
  final String recurrenceRule;
  final List<SubtaskItem> subtasks;
  final DateTime createdAt;
  final DateTime updatedAt;

  String get priorityLabel => 'P$priority';

  TaskItem copyWith({
    String? title,
    String? notesMd,
    String? tag,
    int? priority,
    int? estPomodoros,
    int? donePomodoros,
    bool? isCompleted,
    String? timeSlot,
    String? recurrenceRule,
    List<SubtaskItem>? subtasks,
    DateTime? updatedAt,
  }) {
    return TaskItem(
      id: id,
      title: title ?? this.title,
      notesMd: notesMd ?? this.notesMd,
      tag: tag ?? this.tag,
      priority: priority ?? this.priority,
      estPomodoros: estPomodoros ?? this.estPomodoros,
      donePomodoros: donePomodoros ?? this.donePomodoros,
      isCompleted: isCompleted ?? this.isCompleted,
      timeSlot: timeSlot ?? this.timeSlot,
      recurrenceRule: recurrenceRule ?? this.recurrenceRule,
      subtasks: subtasks ?? this.subtasks,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'notes_md': notesMd,
        'tag': tag,
        'priority': priority,
        'est_pomodoros': estPomodoros,
        'done_pomodoros': donePomodoros,
        'is_completed': isCompleted ? 1 : 0,
        'time_slot': timeSlot,
        'recurrence_rule': recurrenceRule,
        'created_at': createdAt.millisecondsSinceEpoch,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  Map<String, dynamic> toSyncJson() => {
        ...toMap(),
        'subtasks': subtasks.map((s) => s.toMap()).toList(),
      };

  factory TaskItem.fromMap(Map<String, dynamic> m, {List<SubtaskItem>? subtasks}) =>
      TaskItem(
        id: m['id'] as String,
        title: m['title'] as String,
        notesMd: (m['notes_md'] as String?) ?? '',
        tag: (m['tag'] as String?) ?? '#CSE',
        priority: (m['priority'] as int?) ?? 1,
        estPomodoros: (m['est_pomodoros'] as int?) ?? 2,
        donePomodoros: (m['done_pomodoros'] as int?) ?? 0,
        isCompleted: (m['is_completed'] as int? ?? 0) == 1,
        timeSlot: (m['time_slot'] as String?) ?? '',
        recurrenceRule: (m['recurrence_rule'] as String?) ?? '',
        subtasks: subtasks ??
            ((m['subtasks'] as List?)
                    ?.map((e) => SubtaskItem.fromMap(Map<String, dynamic>.from(e as Map)))
                    .toList() ??
                const []),
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (m['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['updated_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

class FocusProfile {
  const FocusProfile({
    required this.id,
    required this.nameEn,
    required this.nameAr,
    required this.focusMinutes,
    required this.shortBreakMinutes,
    required this.longBreakMinutes,
    required this.cyclesBeforeLongBreak,
    this.enableDnd = true,
    this.enablePickupShield = true,
  });

  final String id;
  final String nameEn;
  final String nameAr;
  final int focusMinutes;
  final int shortBreakMinutes;
  final int longBreakMinutes;
  final int cyclesBeforeLongBreak;
  final bool enableDnd;
  final bool enablePickupShield;

  String displayName(bool isArabic) => isArabic ? nameAr : nameEn;

  FocusProfile copyWith({
    String? nameEn,
    String? nameAr,
    int? focusMinutes,
    int? shortBreakMinutes,
    int? longBreakMinutes,
    int? cyclesBeforeLongBreak,
    bool? enableDnd,
    bool? enablePickupShield,
  }) =>
      FocusProfile(
        id: id,
        nameEn: nameEn ?? this.nameEn,
        nameAr: nameAr ?? this.nameAr,
        focusMinutes: focusMinutes ?? this.focusMinutes,
        shortBreakMinutes: shortBreakMinutes ?? this.shortBreakMinutes,
        longBreakMinutes: longBreakMinutes ?? this.longBreakMinutes,
        cyclesBeforeLongBreak: cyclesBeforeLongBreak ?? this.cyclesBeforeLongBreak,
        enableDnd: enableDnd ?? this.enableDnd,
        enablePickupShield: enablePickupShield ?? this.enablePickupShield,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'name_en': nameEn,
        'name_ar': nameAr,
        'focus_minutes': focusMinutes,
        'short_break_minutes': shortBreakMinutes,
        'long_break_minutes': longBreakMinutes,
        'cycles_before_long_break': cyclesBeforeLongBreak,
        'enable_dnd': enableDnd ? 1 : 0,
        'enable_pickup_shield': enablePickupShield ? 1 : 0,
      };

  factory FocusProfile.fromMap(Map<String, dynamic> m) => FocusProfile(
        id: m['id'] as String,
        nameEn: m['name_en'] as String,
        nameAr: m['name_ar'] as String,
        focusMinutes: (m['focus_minutes'] as int?) ?? 50,
        shortBreakMinutes: (m['short_break_minutes'] as int?) ?? 10,
        longBreakMinutes: (m['long_break_minutes'] as int?) ?? 20,
        cyclesBeforeLongBreak: (m['cycles_before_long_break'] as int?) ?? 4,
        enableDnd: (m['enable_dnd'] as int? ?? 1) == 1,
        enablePickupShield: (m['enable_pickup_shield'] as int? ?? 1) == 1,
      );
}

class ManagedApp {
  const ManagedApp({
    required this.packageName,
    required this.appLabel,
    this.category = 'Social',
    this.isMuted = false,
    this.isVip = false,
    this.blockedCount = 0,
  });

  final String packageName;
  final String appLabel;
  final String category;
  final bool isMuted;
  final bool isVip;
  final int blockedCount;

  ManagedApp copyWith({
    String? appLabel,
    String? category,
    bool? isMuted,
    bool? isVip,
    int? blockedCount,
  }) =>
      ManagedApp(
        packageName: packageName,
        appLabel: appLabel ?? this.appLabel,
        category: category ?? this.category,
        isMuted: isMuted ?? this.isMuted,
        isVip: isVip ?? this.isVip,
        blockedCount: blockedCount ?? this.blockedCount,
      );

  Map<String, dynamic> toMap() => {
        'package_name': packageName,
        'app_label': appLabel,
        'category': category,
        'is_muted': isMuted ? 1 : 0,
        'is_vip': isVip ? 1 : 0,
        'blocked_count': blockedCount,
      };

  factory ManagedApp.fromMap(Map<String, dynamic> m) => ManagedApp(
        packageName: m['package_name'] as String,
        appLabel: m['app_label'] as String,
        category: (m['category'] as String?) ?? 'Other',
        isMuted: (m['is_muted'] as int? ?? 0) == 1,
        isVip: (m['is_vip'] as int? ?? 0) == 1,
        blockedCount: (m['blocked_count'] as int?) ?? 0,
      );
}

class QuarantinedNotification {
  const QuarantinedNotification({
    required this.id,
    required this.packageName,
    required this.appLabel,
    required this.sender,
    required this.bodyPreview,
    this.isRead = false,
    required this.receivedAt,
  });

  final String id;
  final String packageName;
  final String appLabel;
  final String sender;
  final String bodyPreview;
  final bool isRead;
  final DateTime receivedAt;

  QuarantinedNotification copyWith({bool? isRead}) => QuarantinedNotification(
        id: id,
        packageName: packageName,
        appLabel: appLabel,
        sender: sender,
        bodyPreview: bodyPreview,
        isRead: isRead ?? this.isRead,
        receivedAt: receivedAt,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'package_name': packageName,
        'app_label': appLabel,
        'sender': sender,
        'body_preview': bodyPreview,
        'is_read': isRead ? 1 : 0,
        'received_at': receivedAt.millisecondsSinceEpoch,
      };

  factory QuarantinedNotification.fromMap(Map<String, dynamic> m) =>
      QuarantinedNotification(
        id: m['id'] as String,
        packageName: m['package_name'] as String,
        appLabel: (m['app_label'] as String?) ?? m['package_name'] as String,
        sender: (m['sender'] as String?) ?? '',
        bodyPreview: (m['body_preview'] as String?) ?? '',
        isRead: (m['is_read'] as int? ?? 0) == 1,
        receivedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['received_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

class FocusSessionRecord {
  const FocusSessionRecord({
    required this.id,
    this.taskId,
    this.taskTitle = '',
    this.tag = '#General',
    required this.profileId,
    required this.plannedSeconds,
    required this.elapsedSeconds,
    this.completed = false,
    this.distractionsBlocked = 0,
    this.pickupAttempts = 0,
    this.interruptionReason = '',
    required this.startedAt,
    required this.endedAt,
  });

  final String id;
  final String? taskId;
  final String taskTitle;
  final String tag;
  final String profileId;
  final int plannedSeconds;
  final int elapsedSeconds;
  final bool completed;
  final int distractionsBlocked;
  final int pickupAttempts;
  final String interruptionReason;
  final DateTime startedAt;
  final DateTime endedAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'task_id': taskId,
        'task_title': taskTitle,
        'tag': tag,
        'profile_id': profileId,
        'planned_seconds': plannedSeconds,
        'elapsed_seconds': elapsedSeconds,
        'completed': completed ? 1 : 0,
        'distractions_blocked': distractionsBlocked,
        'pickup_attempts': pickupAttempts,
        'interruption_reason': interruptionReason,
        'started_at': startedAt.millisecondsSinceEpoch,
        'ended_at': endedAt.millisecondsSinceEpoch,
      };

  factory FocusSessionRecord.fromMap(Map<String, dynamic> m) =>
      FocusSessionRecord(
        id: m['id'] as String,
        taskId: m['task_id'] as String?,
        taskTitle: (m['task_title'] as String?) ?? '',
        tag: (m['tag'] as String?) ?? '#General',
        profileId: (m['profile_id'] as String?) ?? 'deep',
        plannedSeconds: (m['planned_seconds'] as int?) ?? 3000,
        elapsedSeconds: (m['elapsed_seconds'] as int?) ?? 0,
        completed: (m['completed'] as int? ?? 0) == 1,
        distractionsBlocked: (m['distractions_blocked'] as int?) ?? 0,
        pickupAttempts: (m['pickup_attempts'] as int?) ?? 0,
        interruptionReason: (m['interruption_reason'] as String?) ?? '',
        startedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['started_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
        endedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['ended_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

class ParkingNote {
  const ParkingNote({
    required this.id,
    required this.content,
    required this.createdAt,
  });

  final String id;
  final String content;
  final DateTime createdAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'content': content,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory ParkingNote.fromMap(Map<String, dynamic> m) => ParkingNote(
        id: m['id'] as String,
        content: m['content'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(
          (m['created_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

class DailyHabit {
  const DailyHabit({
    required this.id,
    required this.title,
    this.completedDates = const [],
  });

  final String id;
  final String title;
  final List<String> completedDates; // YYYY-MM-DD

  bool isDoneOn(String dateKey) => completedDates.contains(dateKey);

  DailyHabit copyWith({String? title, List<String>? completedDates}) =>
      DailyHabit(
        id: id,
        title: title ?? this.title,
        completedDates: completedDates ?? this.completedDates,
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'completed_dates_json': jsonEncode(completedDates),
      };

  factory DailyHabit.fromMap(Map<String, dynamic> m) {
    final raw = (m['completed_dates_json'] as String?) ?? '[]';
    final list = (jsonDecode(raw) as List).map((e) => e.toString()).toList();
    return DailyHabit(
      id: m['id'] as String,
      title: m['title'] as String,
      completedDates: list,
    );
  }
}

class DiscoveredPeer {
  const DiscoveredPeer({
    required this.deviceId,
    required this.name,
    required this.role,
    required this.platform,
    required this.host,
    required this.port,
    required this.seenAt,
  });

  final String deviceId;
  final String name;
  final DeviceRole role;
  final String platform;
  final String host;
  final int port;
  final DateTime seenAt;
}

class AndroidPermissionState {
  const AndroidPermissionState({
    this.notificationListener = false,
    this.dndAccess = false,
    this.usageStats = false,
    this.overlay = false,
    this.exactAlarm = true,
    this.batteryUnrestricted = true,
    this.batteryLevel = -1,
    this.isCharging = false,
    this.isDndActive = false,
  });

  final bool notificationListener;
  final bool dndAccess;
  final bool usageStats;
  final bool overlay;
  final bool exactAlarm;
  final bool batteryUnrestricted;
  final int batteryLevel;
  final bool isCharging;
  final bool isDndActive;

  factory AndroidPermissionState.fromMap(Map<dynamic, dynamic> m) =>
      AndroidPermissionState(
        notificationListener: m['notificationListener'] == true,
        dndAccess: m['dndAccess'] == true,
        usageStats: m['usageStats'] == true,
        overlay: m['overlay'] == true,
        exactAlarm: m['exactAlarm'] != false,
        batteryUnrestricted: m['batteryUnrestricted'] != false,
        batteryLevel: (m['batteryLevel'] as int?) ?? -1,
        isCharging: m['isCharging'] == true,
        isDndActive: m['isDndActive'] == true,
      );
}

class SpotifyPlaylistItem {
  const SpotifyPlaylistItem({
    required this.id,
    required this.title,
    required this.uriOrUrl,
  });

  final String id;
  final String title;
  final String uriOrUrl;

  /// Converts an https://open.spotify.com/playlist/XYZ URL into spotify:playlist:XYZ
  /// so the desktop/Android Spotify app launches directly when installed.
  String get nativeSpotifyUri {
    final trimmed = uriOrUrl.trim();
    if (trimmed.startsWith('spotify:')) return trimmed;
    final match = RegExp(
      r'open\.spotify\.com/(playlist|album|track|show)/([A-Za-z0-9]+)',
    ).firstMatch(trimmed);
    if (match != null) {
      return 'spotify:${match.group(1)}:${match.group(2)}';
    }
    return trimmed;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'uri_or_url': uriOrUrl,
      };

  factory SpotifyPlaylistItem.fromMap(Map<String, dynamic> m) =>
      SpotifyPlaylistItem(
        id: m['id'] as String,
        title: m['title'] as String,
        uriOrUrl: m['uri_or_url'] as String,
      );
}

class CanvasPoint {
  const CanvasPoint(this.x, this.y);
  final double x; // Normalized 0..1 so Samsung Tab & Windows 11 scale identically
  final double y;

  List<double> toList() => [x, y];
  factory CanvasPoint.fromList(List<dynamic> l) =>
      CanvasPoint((l[0] as num).toDouble(), (l[1] as num).toDouble());
}

class CanvasStroke {
  const CanvasStroke({
    required this.id,
    required this.colorValue,
    required this.width,
    required this.points,
  });

  final String id;
  final int colorValue;
  final double width;
  final List<CanvasPoint> points;

  Map<String, dynamic> toJson() => {
        'id': id,
        'color': colorValue,
        'width': width,
        'pts': points.map((p) => p.toList()).toList(),
      };

  factory CanvasStroke.fromJson(Map<String, dynamic> m) => CanvasStroke(
        id: (m['id'] as String?) ?? '',
        colorValue: (m['color'] as int?) ?? 0xFFE8824A,
        width: ((m['width'] as num?) ?? 3.0).toDouble(),
        points: ((m['pts'] as List?) ?? const [])
            .map((e) => CanvasPoint.fromList(e as List<dynamic>))
            .toList(),
      );
}

class StudyNoteItem {
  const StudyNoteItem({
    required this.id,
    required this.title,
    this.tag = '#CSE',
    this.source = 'live_canvas', // 'samsung_notes' | 'live_canvas' | 'markdown'
    this.markdownBody = '',
    this.attachmentName = '',
    this.attachmentPath = '',
    this.attachmentMime = '',
    this.strokes = const [],
    required this.updatedAt,
  });

  final String id;
  final String title;
  final String tag;
  final String source;
  final String markdownBody;
  final String attachmentName;
  final String attachmentPath;
  final String attachmentMime;
  final List<CanvasStroke> strokes;
  final DateTime updatedAt;

  StudyNoteItem copyWith({
    String? title,
    String? tag,
    String? source,
    String? markdownBody,
    String? attachmentName,
    String? attachmentPath,
    String? attachmentMime,
    List<CanvasStroke>? strokes,
    DateTime? updatedAt,
  }) =>
      StudyNoteItem(
        id: id,
        title: title ?? this.title,
        tag: tag ?? this.tag,
        source: source ?? this.source,
        markdownBody: markdownBody ?? this.markdownBody,
        attachmentName: attachmentName ?? this.attachmentName,
        attachmentPath: attachmentPath ?? this.attachmentPath,
        attachmentMime: attachmentMime ?? this.attachmentMime,
        strokes: strokes ?? this.strokes,
        updatedAt: updatedAt ?? DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'title': title,
        'tag': tag,
        'source': source,
        'markdown_body': markdownBody,
        'attachment_name': attachmentName,
        'attachment_path': attachmentPath,
        'attachment_mime': attachmentMime,
        'strokes_json': jsonEncode(strokes.map((s) => s.toJson()).toList()),
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory StudyNoteItem.fromMap(Map<String, dynamic> m) {
    final rawStrokes = (m['strokes_json'] as String?) ?? '[]';
    final decoded = (jsonDecode(rawStrokes) as List?) ?? const [];
    return StudyNoteItem(
      id: m['id'] as String,
      title: m['title'] as String,
      tag: (m['tag'] as String?) ?? '#CSE',
      source: (m['source'] as String?) ?? 'live_canvas',
      markdownBody: (m['markdown_body'] as String?) ?? '',
      attachmentName: (m['attachment_name'] as String?) ?? '',
      attachmentPath: (m['attachment_path'] as String?) ?? '',
      attachmentMime: (m['attachment_mime'] as String?) ?? '',
      strokes: decoded
          .map((e) => CanvasStroke.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        (m['updated_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }
}

class WhatsAppVipMessage {
  const WhatsAppVipMessage({
    required this.id,
    required this.chatName,
    required this.sender,
    required this.body,
    this.isFromMe = false,
    this.canReply = false,
    required this.receivedAt,
  });

  final String id;
  final String chatName;
  final String sender;
  final String body;
  final bool isFromMe;
  final bool canReply;
  final DateTime receivedAt;

  Map<String, dynamic> toMap() => {
        'id': id,
        'chat_name': chatName,
        'sender': sender,
        'body': body,
        'is_from_me': isFromMe ? 1 : 0,
        'can_reply': canReply ? 1 : 0,
        'received_at': receivedAt.millisecondsSinceEpoch,
      };

  factory WhatsAppVipMessage.fromMap(Map<String, dynamic> m) => WhatsAppVipMessage(
        id: m['id'] as String,
        chatName: (m['chat_name'] as String?) ?? (m['chatName'] as String?) ?? '',
        sender: (m['sender'] as String?) ?? '',
        body: (m['body'] as String?) ?? '',
        isFromMe: (m['is_from_me'] == true) || ((m['is_from_me'] as int? ?? 0) == 1) || (m['isFromMe'] == true),
        canReply: (m['can_reply'] == true) || ((m['can_reply'] as int? ?? 0) == 1) || (m['canReply'] == true),
        receivedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['received_at'] as int?) ?? (m['receivedAt'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

/// Tombstone record preventing offline-deleted items from resurrecting on LAN reconnect (v4.2).
class SyncTombstone {
  const SyncTombstone({
    required this.entityType,
    required this.entityId,
    required this.deletedAt,
  });

  final String entityType; // 'task' | 'study_note' | 'parking_note' | 'exam'
  final String entityId;
  final DateTime deletedAt;

  Map<String, dynamic> toMap() => {
        'entity_type': entityType,
        'entity_id': entityId,
        'deleted_at': deletedAt.millisecondsSinceEpoch,
      };

  factory SyncTombstone.fromMap(Map<String, dynamic> m) => SyncTombstone(
        entityType: m['entity_type'] as String,
        entityId: m['entity_id'] as String,
        deletedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['deleted_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}

/// Engineering Exam Countdown & Syllabus-to-Daily-Pomodoro Planner item (v4.4).
class ExamPlanItem {
  const ExamPlanItem({
    required this.id,
    required this.courseTag,
    required this.title,
    required this.examDate,
    required this.totalChapters,
    this.completedChapters = 0,
    this.minutesPerChapter = 50,
    this.notes = '',
    required this.updatedAt,
  });

  final String id;
  final String courseTag;
  final String title;
  final DateTime examDate;
  final int totalChapters;
  final int completedChapters;
  final int minutesPerChapter;
  final String notes;
  final DateTime updatedAt;

  int get daysRemaining {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(examDate.year, examDate.month, examDate.day);
    return target.difference(today).inDays.clamp(0, 3650);
  }

  int get remainingChapters => (totalChapters - completedChapters).clamp(0, totalChapters);

  double get progress =>
      totalChapters <= 0 ? 1.0 : (completedChapters / totalChapters).clamp(0.0, 1.0);

  int dailyPomodorosNeeded({int focusMinutesPerBlock = 50}) {
    if (remainingChapters <= 0) return 0;
    final totalMins = remainingChapters * minutesPerChapter;
    final days = daysRemaining <= 0 ? 1 : daysRemaining;
    final minsPerDay = totalMins / days;
    return (minsPerDay / focusMinutesPerBlock.clamp(15, 120)).ceil().clamp(1, 20);
  }

  ExamPlanItem copyWith({
    String? courseTag,
    String? title,
    DateTime? examDate,
    int? totalChapters,
    int? completedChapters,
    int? minutesPerChapter,
    String? notes,
    DateTime? updatedAt,
  }) =>
      ExamPlanItem(
        id: id,
        courseTag: courseTag ?? this.courseTag,
        title: title ?? this.title,
        examDate: examDate ?? this.examDate,
        totalChapters: totalChapters ?? this.totalChapters,
        completedChapters: completedChapters ?? this.completedChapters,
        minutesPerChapter: minutesPerChapter ?? this.minutesPerChapter,
        notes: notes ?? this.notes,
        updatedAt: updatedAt ?? DateTime.now(),
      );

  Map<String, dynamic> toMap() => {
        'id': id,
        'course_tag': courseTag,
        'title': title,
        'exam_date': examDate.millisecondsSinceEpoch,
        'total_chapters': totalChapters,
        'completed_chapters': completedChapters,
        'minutes_per_chapter': minutesPerChapter,
        'notes': notes,
        'updated_at': updatedAt.millisecondsSinceEpoch,
      };

  factory ExamPlanItem.fromMap(Map<String, dynamic> m) => ExamPlanItem(
        id: m['id'] as String,
        courseTag: (m['course_tag'] as String?) ?? '#CSE',
        title: m['title'] as String,
        examDate: DateTime.fromMillisecondsSinceEpoch(
          (m['exam_date'] as int?) ?? DateTime.now().add(const Duration(days: 7)).millisecondsSinceEpoch,
        ),
        totalChapters: (m['total_chapters'] as int?) ?? 6,
        completedChapters: (m['completed_chapters'] as int?) ?? 0,
        minutesPerChapter: (m['minutes_per_chapter'] as int?) ?? 50,
        notes: (m['notes'] as String?) ?? '',
        updatedAt: DateTime.fromMillisecondsSinceEpoch(
          (m['updated_at'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
        ),
      );
}
