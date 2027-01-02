import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../core/l10n/app_strings.dart';
import '../core/theme/app_theme.dart';
import '../core/utils/ics_parser.dart';
import '../core/utils/mongez_logger.dart';
import '../data/db/database_service.dart';
import '../data/models/models.dart';
import '../services/android_bridge.dart';
import '../services/lan_sync_service.dart';
import '../services/media_control_service.dart';
import '../services/sound_service.dart';
import '../services/sync_transport.dart';
import 'modules/insights_engine.dart';
import 'modules/sync_merge_engine.dart';
import 'modules/timer_engine.dart';

part 'modules/timer_controller_part.dart';
part 'modules/tasks_exams_part.dart';
part 'modules/notes_controller_part.dart';
part 'modules/shield_controller_part.dart';
part 'modules/sync_controller_part.dart';

/// Isolated immutable state for 1-second timer updates.
/// Updating this ONLY repaints the clock ring/HUD — zero whole-app rebuilds!
@immutable
class TimerTickState {
  const TimerTickState({
    required this.secondsLeft,
    required this.totalSeconds,
    required this.isRunning,
    required this.phase,
    required this.isAlarmRinging,
    this.overtimeSeconds = 0,
    this.alarmHeadline = '',
    this.alarmDetail = '',
  });

  final int secondsLeft;
  final int totalSeconds;
  final bool isRunning;
  final FocusPhase phase;
  final bool isAlarmRinging;
  final int overtimeSeconds;
  final String alarmHeadline;
  final String alarmDetail;

  bool get isInOvertime => overtimeSeconds > 0;

  double get progress => isInOvertime
      ? 1.0
      : (totalSeconds <= 0
          ? 0.0
          : ((totalSeconds - secondsLeft) / totalSeconds).clamp(0.0, 1.0));
}

/// Isolated appearance state so MaterialApp ONLY rebuilds when Theme/Style/Language changes.
@immutable
class AppearanceState {
  const AppearanceState({
    required this.langCode,
    required this.themeMode,
    required this.visualStyle,
    required this.accentPreset,
    required this.cornerStyle,
    required this.textScale,
    required this.ambientEnabled,
    required this.reduceMotion,
    required this.initialized,
  });

  final String langCode;
  final ThemeMode themeMode;
  final AppVisualStyle visualStyle;
  final AccentColorPreset accentPreset;
  final CornerStyle? cornerStyle;
  final double textScale;
  final bool ambientEnabled;
  final bool reduceMotion;
  final bool initialized;
}

class StudyAlarmItem {
  const StudyAlarmItem({
    required this.id,
    required this.hour,
    required this.minute,
    required this.label,
    this.enabled = true,
  });

  final String id;
  final int hour;
  final int minute;
  final String label;
  final bool enabled;

  String get formattedTime =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  StudyAlarmItem copyWith({bool? enabled, String? label}) => StudyAlarmItem(
        id: id,
        hour: hour,
        minute: minute,
        label: label ?? this.label,
        enabled: enabled ?? this.enabled,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'hour': hour,
        'minute': minute,
        'label': label,
        'enabled': enabled,
      };

  factory StudyAlarmItem.fromJson(Map<String, dynamic> m) => StudyAlarmItem(
        id: m['id'] as String,
        hour: m['hour'] as int,
        minute: m['minute'] as int,
        label: (m['label'] as String?) ?? '',
        enabled: m['enabled'] != false,
      );
}

/// Modular, zero-lag AppController coordinator for Mongez (مُنجِز) v5.0.
/// Domain subsystems live cleanly in `lib/state/modules/*_part.dart`.
class AppController extends ChangeNotifier {
  AppController({
    DatabaseService? db,
    AndroidBridge? androidBridge,
    LanSyncService? lanSync,
    FocusSoundService? soundService,
    MediaControlService? mediaControl,
  })  : db = db ?? DatabaseService(),
        androidBridge = androidBridge ?? AndroidBridge(),
        lanSync = lanSync ?? LanSyncService(),
        soundService = soundService ?? FocusSoundService() {
    this.mediaControl = mediaControl ?? MediaControlService(this.androidBridge);
  }

  final DatabaseService db;
  final AndroidBridge androidBridge;
  final LanSyncService lanSync;
  final FocusSoundService soundService;
  late final MediaControlService mediaControl;

  // Fine-grained ValueNotifiers for locked 60/120 FPS performance
  final ValueNotifier<TimerTickState> timerNotifier = ValueNotifier(
    const TimerTickState(
      secondsLeft: 50 * 60,
      totalSeconds: 50 * 60,
      isRunning: false,
      phase: FocusPhase.focus,
      isAlarmRinging: false,
    ),
  );

  final ValueNotifier<AppearanceState> appearanceNotifier = ValueNotifier(
    const AppearanceState(
      langCode: 'ar',
      themeMode: ThemeMode.dark,
      visualStyle: AppVisualStyle.obsidian,
      accentPreset: AccentColorPreset.styleDefault,
      cornerStyle: null,
      textScale: 1.0,
      ambientEnabled: true,
      reduceMotion: false,
      initialized: false,
    ),
  );

  bool initialized = false;
  bool onboardingCompleted = true;

  // Appearance & Identity
  String langCode = 'ar';
  ThemeMode themeMode = ThemeMode.dark;
  AppVisualStyle visualStyle = AppVisualStyle.obsidian;
  ClockFaceStyle clockFaceStyle = ClockFaceStyle.auraBento;
  bool liveDropEnabled = true;
  LiveDropStyle liveDropStyle = LiveDropStyle.mediaCard;
  bool flowOvertimeEnabled = false;
  int overtimeSeconds = 0;
  int completionBurstCounter = 0;
  int lastCompletedMinutes = 50;
  AccentColorPreset accentPreset = AccentColorPreset.styleDefault;
  CornerStyle? cornerStyle;
  double textScale = 1.0;
  bool ambientEnabled = true;
  bool reduceMotion = false;
  String localDeviceId = '';
  String localDeviceName = '';
  DeviceRole localRole = DeviceRole.laptop;
  bool isMiniHudMode = false;
  bool isTabletDeskMode = false;
  bool isPhoneVaultOpen = false;
  String? lockedBlockedAppName;
  String? pickupAlertAppName;

  // Persisted Collections
  List<TaskItem> tasks = [];
  List<FocusProfile> profiles = [];
  List<ManagedApp> managedApps = [];
  List<FocusSessionRecord> sessions = [];
  List<QuarantinedNotification> quarantined = [];
  List<ParkingNote> parkingNotes = [];
  List<DailyHabit> habits = [];
  List<PairedDevice> pairedDevices = [];
  List<SpotifyPlaylistItem> spotifyPlaylists = [];
  List<StudyNoteItem> studyNotes = [];
  List<StudyAlarmItem> studyAlarms = [];
  List<ExamPlanItem> examPlans = [];
  Map<String, SyncTombstone> tombstones = {};
  List<String> waVipChats = ['ماما', 'بابا', 'Mom', 'Dad'];
  List<String> waUpperPassThroughChats = [];
  List<String> recentWaChats = [];
  List<WhatsAppVipMessage> waMessages = [];

  // Pomodoro Alarm & Audio Settings
  bool alarmEnabled = true;
  bool breakAlarmGentleChime = true;
  bool alarmVibrate = true;
  AlarmTone alarmTone = AlarmTone.zenBell;
  bool isAlarmRinging = false;
  String alarmHeadline = '';
  String alarmDetail = '';
  Timer? _alarmAutoStopTimer;
  Timer? _clockAlarmCheckTimer;
  String _lastTriggeredAlarmMinute = '';

  // Spotify, Auto-Cycle Breaks & Samsung Notes Bridge settings
  bool autoStartBreak = true;
  bool autoStartNextFocus = true;
  bool autoSpotifyOnFocus = false;
  String? selectedSpotifyId;
  String? activeStudyNoteId;
  String samsungNotesWatchFolder = '';
  final Set<String> _syncedWatchFileStamps = {};
  Timer? _folderWatchTimer;

  // Live Discovery & Device Telemetry
  List<DiscoveredPeer> discoveredPeers = [];
  Set<String> onlineDeviceIds = {};
  AndroidPermissionState androidStatus = const AndroidPermissionState();
  String vipKeywords = 'ماما, بابا, Mom, Dad, OTP, عاجل, urgent';
  bool remotePhoneDnd = false;
  bool dndDuringFocus = true;
  bool antiPickupDuringFocus = true;

  // Focus Timer State (Wall-Clock backed in v4.2!)
  String activeProfileId = 'deep';
  String? activeTaskId;
  FocusPhase focusPhase = FocusPhase.focus;
  bool isTimerRunning = false;
  int totalSeconds = 50 * 60;
  int secondsLeft = 50 * 60;
  int completedCycles = 0;
  int? _sessionEndEpochMs;
  DateTime? _sessionStartedAt;
  int _sessionDistractions = 0;
  int _sessionPickups = 0;

  String? statusBanner;

  Timer? _tickTimer;
  Timer? _telemetryTimer;
  final List<StreamSubscription<dynamic>> _subs = [];

  AppStrings get s => AppStrings(langCode);
  bool get isArabic => langCode == 'ar';
  bool get isDark => themeMode == ThemeMode.dark;
  int? get sessionEndEpochMs => _sessionEndEpochMs;

  void _notify() => notifyListeners();

  FocusProfile get activeProfile => profiles.firstWhere(
        (p) => p.id == activeProfileId,
        orElse: () => profiles.isNotEmpty
            ? profiles.first
            : const FocusProfile(
                id: 'deep',
                nameEn: 'Deep Coding (50/10)',
                nameAr: 'كودينج عميق (50/10)',
                focusMinutes: 50,
                shortBreakMinutes: 10,
                longBreakMinutes: 25,
                cyclesBeforeLongBreak: 4,
              ),
      );

  TaskItem? get activeTask {
    if (activeTaskId == null) return null;
    for (final t in tasks) {
      if (t.id == activeTaskId) return t;
    }
    return null;
  }

  int get unreadQuarantineCount => quarantined.where((q) => !q.isRead).length;
  int get mutedAppsCount => managedApps.where((a) => a.isMuted).length;

  PairedDevice? get pairedPhone {
    for (final d in pairedDevices) {
      if (d.role == DeviceRole.phone) return d;
    }
    return null;
  }

  static String formatTime(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  void _syncTimerNotifier() {
    timerNotifier.value = TimerTickState(
      secondsLeft: secondsLeft,
      totalSeconds: totalSeconds,
      isRunning: isTimerRunning,
      phase: focusPhase,
      isAlarmRinging: isAlarmRinging,
      overtimeSeconds: overtimeSeconds,
      alarmHeadline: alarmHeadline,
      alarmDetail: alarmDetail,
    );
  }

  void _syncAppearanceNotifier() {
    appearanceNotifier.value = AppearanceState(
      langCode: langCode,
      themeMode: themeMode,
      visualStyle: visualStyle,
      accentPreset: accentPreset,
      cornerStyle: cornerStyle,
      textScale: textScale,
      ambientEnabled: ambientEnabled,
      reduceMotion: reduceMotion,
      initialized: initialized,
    );
  }

  Future<void> _recordTombstone(String entityType, String entityId, DateTime deletedAt) async {
    final tomb = SyncTombstone(
      entityType: entityType,
      entityId: entityId,
      deletedAt: deletedAt,
    );
    tombstones['$entityType:$entityId'] = tomb;
    unawaited(db.upsertTombstone(tomb));
  }

  // ---------- Initialization ----------
  Future<void> init({String? dbOverridePath, bool enableNetwork = true}) async {
    if (dbOverridePath == null) {
      await MongezLogger.init();
    }
    await db.init(overridePath: dbOverridePath);
    MongezLogger.info('App', 'Mongez v5.0 database initialized');

    final settings = await db.getAllSettings();
    langCode = settings['lang'] ?? 'ar';
    themeMode = (settings['theme'] ?? 'dark') == 'light'
        ? ThemeMode.light
        : ThemeMode.dark;
    visualStyle = AppVisualStyle.values.firstWhere(
      (s) => s.name == (settings['visual_style'] ?? 'obsidian'),
      orElse: () => AppVisualStyle.obsidian,
    );
    clockFaceStyle = ClockFaceStyle.values.firstWhere(
      (c) => c.name == (settings['clock_face_style'] ?? 'auraBento'),
      orElse: () => ClockFaceStyle.auraBento,
    );
    liveDropEnabled = (settings['live_drop_enabled'] ?? '1') == '1';
    liveDropStyle = LiveDropStyle.values.firstWhere(
      (d) => d.name == (settings['live_drop_style'] ?? 'mediaCard'),
      orElse: () => LiveDropStyle.mediaCard,
    );
    flowOvertimeEnabled = (settings['flow_overtime_enabled'] ?? '0') == '1';
    accentPreset = AccentColorPreset.values.firstWhere(
      (a) => a.name == (settings['accent_preset'] ?? 'styleDefault'),
      orElse: () => AccentColorPreset.styleDefault,
    );
    final savedCorner = settings['corner_style'] ?? '';
    cornerStyle = savedCorner.isEmpty
        ? null
        : CornerStyle.values.firstWhere(
            (c) => c.name == savedCorner,
            orElse: () => CornerStyle.balanced,
          );
    textScale = (double.tryParse(settings['text_scale'] ?? '1.0') ?? 1.0).clamp(0.88, 1.18);
    ambientEnabled = (settings['ambient_enabled'] ?? '1') == '1';
    reduceMotion = (settings['reduce_motion'] ?? '0') == '1';
    onboardingCompleted = (settings['onboarding_done'] ?? '0') == '1';
    vipKeywords = settings['vip_keywords'] ?? vipKeywords;
    final savedWaVip = settings['wa_vip_chats'];
    if (savedWaVip != null) {
      waVipChats = savedWaVip
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    final savedWaUpper = settings['wa_upper_passthrough'];
    if (savedWaUpper != null) {
      waUpperPassThroughChats = savedWaUpper
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    dndDuringFocus = (settings['dnd_during_focus'] ?? '1') == '1';
    antiPickupDuringFocus = (settings['anti_pickup_during_focus'] ?? '1') == '1';
    autoStartBreak = (settings['auto_start_break'] ?? '1') == '1';
    autoStartNextFocus = (settings['auto_start_next_focus'] ?? '1') == '1';
    autoSpotifyOnFocus = (settings['auto_spotify_on_focus'] ?? '0') == '1';
    alarmEnabled = (settings['alarm_enabled'] ?? '1') == '1';
    breakAlarmGentleChime = (settings['break_alarm_gentle'] ?? '1') == '1';
    alarmVibrate = (settings['alarm_vibrate'] ?? '1') == '1';
    alarmTone = AlarmTone.values.firstWhere(
      (t) => t.name == (settings['alarm_tone'] ?? 'zenBell'),
      orElse: () => AlarmTone.zenBell,
    );
    selectedSpotifyId = settings['selected_spotify_id'];
    samsungNotesWatchFolder = settings['samsung_watch_folder'] ?? '';
    activeProfileId = settings['active_profile'] ?? 'deep';

    final rawAlarms = settings['study_alarms_json'];
    if (rawAlarms != null && rawAlarms.isNotEmpty) {
      try {
        studyAlarms = (jsonDecode(rawAlarms) as List)
            .map((e) => StudyAlarmItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList();
      } catch (e) {
        MongezLogger.warn('Alarms', 'Failed decoding saved alarms: $e');
      }
    }

    localDeviceId = settings['device_id'] ?? _genId('dev');
    if (!settings.containsKey('device_id')) {
      await db.setSetting('device_id', localDeviceId);
    }

    localDeviceName = settings['device_name'] ?? _defaultDeviceName();
    if (!settings.containsKey('device_name')) {
      await db.setSetting('device_name', localDeviceName);
    }

    final savedRole = settings['device_role'];
    if (savedRole != null) {
      localRole = DeviceRole.values.firstWhere(
        (e) => e.name == savedRole,
        orElse: () => Platform.isWindows ? DeviceRole.laptop : DeviceRole.phone,
      );
    } else {
      localRole = Platform.isWindows ? DeviceRole.laptop : DeviceRole.phone;
      await db.setSetting('device_role', localRole.name);
    }

    await _reloadAllFromDb();

    final prof = activeProfile;
    totalSeconds = prof.focusMinutes * 60;
    secondsLeft = totalSeconds;
    await _restoreWallClockSessionIfActive(settings);
    _syncTimerNotifier();

    initialized = true;
    _syncAppearanceNotifier();
    notifyListeners();

    if (androidBridge.isSupported) {
      androidBridge.startListening();
      _subs.add(androidBridge.onNotificationQuarantined.listen(_onLocalQuarantined));
      _subs.add(androidBridge.onBlockedAppOpened.listen(_onLocalBlockedAppOpened));
      _subs.add(androidBridge.onSharedNoteReceived.listen(_onAndroidSharedNote));
      _subs.add(androidBridge.onWaVipMessage.listen(_onLocalWaVipMessage));
      _subs.add(androidBridge.onOpenDeepFocusVault.listen(_onOpenDeepFocusVault));
      _subs.add(androidBridge.onNotifTimerAction.listen(_onNotifTimerAction));
      unawaited(_bootstrapAndroidInBackground());
    }

    if (enableNetwork) {
      unawaited(_initLanSync());
      _startClockAlarmWatcher();
    }
    _startSamsungFolderWatcher();
  }

  Future<void> _bootstrapAndroidInBackground() async {
    await refreshAndroidStatus();
    await _drainMissedQuarantined();
    await _drainPendingWaMessages();
    await refreshRecentWaChats();
    await _drainPendingSharedNotes();
    await _pushRulesToAndroidNative();
    await _syncHomeWidgets();
    for (final alm in studyAlarms) {
      if (alm.enabled) {
        unawaited(androidBridge.scheduleDailyAlarm(
          id: _alarmIntId(alm.id),
          hour: alm.hour,
          minute: alm.minute,
          label: alm.label,
        ));
      }
    }
    await syncInstalledAndroidApps();
  }

  String _defaultDeviceName() {
    if (Platform.isWindows) {
      return Platform.localHostname.isNotEmpty
          ? Platform.localHostname
          : 'Windows 11 Laptop';
    }
    return 'Android Device';
  }

  String _genId(String prefix) {
    final rng = Random.secure();
    final rand = rng.nextInt(1 << 30).toRadixString(36);
    return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$rand';
  }

  Future<void> _reloadAllFromDb() async {
    tasks = await db.getTasks();
    profiles = await db.getProfiles();
    managedApps = await db.getManagedApps();
    sessions = await db.getFocusSessions();
    quarantined = await db.getQuarantined();
    parkingNotes = await db.getParkingNotes();
    habits = await db.getHabits();
    pairedDevices = await db.getDevices();
    spotifyPlaylists = await db.getSpotifyPlaylists();
    studyNotes = await db.getStudyNotes();
    waMessages = await db.getWaMessages();
    examPlans = await db.getExamPlans();
    final loadedTombs = await db.getTombstones();
    tombstones = {
      for (final t in loadedTombs) '${t.entityType}:${t.entityId}': t,
    };

    if (activeStudyNoteId == null && studyNotes.isNotEmpty) {
      activeStudyNoteId = studyNotes.first.id;
    }
    if (selectedSpotifyId == null && spotifyPlaylists.isNotEmpty) {
      selectedSpotifyId = spotifyPlaylists.first.id;
    }
    if (activeTaskId == null && tasks.any((t) => !t.isCompleted)) {
      activeTaskId = tasks.firstWhere((t) => !t.isCompleted).id;
    }
  }

  Future<void> completeOnboarding() async {
    onboardingCompleted = true;
    await db.setSetting('onboarding_done', '1');
    notifyListeners();
  }

  // ---------- Appearance & Device Identity ----------
  Future<void> setLanguage(String code) async {
    langCode = code;
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('lang', code));
    // Immediately refresh all 6 Android Home Widgets to match the new EN/AR language!
    unawaited(_syncHomeWidgets());
  }

  Future<void> toggleLanguage() => setLanguage(langCode == 'ar' ? 'en' : 'ar');

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('theme', mode == ThemeMode.light ? 'light' : 'dark'));
  }

  Future<void> toggleTheme() =>
      setThemeMode(themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark);

  Future<void> setVisualStyle(AppVisualStyle style) async {
    visualStyle = style;
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('visual_style', style.name));
  }

  Future<void> setAccentPreset(AccentColorPreset preset) async {
    accentPreset = preset;
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('accent_preset', preset.name));
  }

  Future<void> setCornerStyle(CornerStyle? style) async {
    cornerStyle = style;
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('corner_style', style?.name ?? ''));
  }

  Future<void> setTextScale(double scale) async {
    textScale = scale.clamp(0.88, 1.18);
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('text_scale', textScale.toStringAsFixed(2)));
  }

  Future<void> setAmbientEnabled(bool enabled) async {
    ambientEnabled = enabled;
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('ambient_enabled', enabled ? '1' : '0'));
  }

  Future<void> setReduceMotion(bool enabled) async {
    reduceMotion = enabled;
    _syncAppearanceNotifier();
    notifyListeners();
    unawaited(db.setSetting('reduce_motion', enabled ? '1' : '0'));
  }

  Future<void> setClockFaceStyle(ClockFaceStyle style) async {
    clockFaceStyle = style;
    notifyListeners();
    unawaited(db.setSetting('clock_face_style', style.name));
  }

  Future<void> setLiveDropEnabled(bool enabled) async {
    liveDropEnabled = enabled;
    notifyListeners();
    unawaited(db.setSetting('live_drop_enabled', enabled ? '1' : '0'));
    if (androidBridge.isSupported) {
      unawaited(_pushLiveDropOverlay(active: enabled && isTimerRunning));
    }
  }

  Future<void> setLiveDropStyle(LiveDropStyle style) async {
    liveDropStyle = style;
    notifyListeners();
    unawaited(db.setSetting('live_drop_style', style.name));
    if (androidBridge.isSupported && liveDropEnabled && isTimerRunning) {
      unawaited(_pushLiveDropOverlay(active: true));
    }
  }

  Future<void> setFlowOvertimeEnabled(bool enabled) async {
    flowOvertimeEnabled = enabled;
    notifyListeners();
    unawaited(db.setSetting('flow_overtime_enabled', enabled ? '1' : '0'));
  }

  Future<void> setLocalDeviceIdentity({
    required String name,
    required DeviceRole role,
  }) async {
    localDeviceName = name.trim().isEmpty ? localDeviceName : name.trim();
    localRole = role;
    notifyListeners();
    await db.setSetting('device_name', localDeviceName);
    await db.setSetting('device_role', localRole.name);
    if (lanSync.isRunning) {
      await lanSync.start(
        localDeviceId: localDeviceId,
        localDeviceName: localDeviceName,
        localRole: localRole,
        pairedDevices: pairedDevices,
      );
    }
  }

  void setMiniHudMode(bool enabled) {
    isMiniHudMode = enabled;
    notifyListeners();
  }

  void setTabletDeskMode(bool enabled) {
    isTabletDeskMode = enabled;
    notifyListeners();
  }

  void setPhoneVaultOpen(bool open) {
    isPhoneVaultOpen = open;
    if (!open) {
      lockedBlockedAppName = null;
    }
    notifyListeners();
  }

  void dismissPickupAlert() {
    pickupAlertAppName = null;
    notifyListeners();
  }

  void showBanner(String msg) {
    statusBanner = msg;
    notifyListeners();
  }

  void clearBanner() {
    statusBanner = null;
    notifyListeners();
  }

  // ---------- Core Engineering Analytics ----------
  String _dateKey(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  int get todayDeepMinutes {
    final today = _dateKey(DateTime.now());
    int sec = 0;
    for (final s in sessions) {
      if (_dateKey(s.startedAt) == today) sec += s.elapsedSeconds;
    }
    return sec ~/ 60;
  }

  double get totalDeepHours {
    int sec = 0;
    for (final s in sessions) {
      sec += s.elapsedSeconds;
    }
    return sec / 3600.0;
  }

  int get currentStreakDays {
    final activeDays = sessions
        .where((s) => s.elapsedSeconds >= 300)
        .map((s) => _dateKey(s.startedAt))
        .toSet();
    if (activeDays.isEmpty) return 0;
    int streak = 0;
    var cursor = DateTime.now();
    if (!activeDays.contains(_dateKey(cursor))) {
      cursor = cursor.subtract(const Duration(days: 1));
    }
    while (activeDays.contains(_dateKey(cursor))) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  int get dailyFayeqScore {
    final focusPart = (todayDeepMinutes / 180.0 * 60).clamp(0, 60);
    final totalTasks = tasks.length;
    final doneTasks = tasks.where((t) => t.isCompleted).length;
    final taskPart = totalTasks == 0 ? 20.0 : (doneTasks / totalTasks * 30.0);
    final shieldPart = mutedAppsCount > 0 ? 10.0 : 0.0;
    return (focusPart + taskPart + shieldPart).round().clamp(0, 100);
  }

  List<int> get heatmap84Days {
    final minsByDay = <String, int>{};
    for (final s in sessions) {
      final k = _dateKey(s.startedAt);
      minsByDay[k] = (minsByDay[k] ?? 0) + (s.elapsedSeconds ~/ 60);
    }
    final now = DateTime.now();
    return List.generate(84, (i) {
      final day = now.subtract(Duration(days: 83 - i));
      final m = minsByDay[_dateKey(day)] ?? 0;
      if (m == 0) return 0;
      if (m < 30) return 1;
      if (m < 90) return 2;
      if (m < 180) return 3;
      return 4;
    });
  }

  Map<String, int> get minutesByTag {
    final map = <String, int>{};
    for (final s in sessions) {
      final tag = s.tag.isEmpty ? '#Focus' : s.tag;
      map[tag] = (map[tag] ?? 0) + (s.elapsedSeconds ~/ 60);
    }
    return map;
  }

  Map<String, int> get focusMinutesByPeriod {
    final map = <String, int>{
      'morning': 0,
      'afternoon': 0,
      'evening': 0,
      'night': 0,
    };
    for (final s in sessions) {
      final h = s.startedAt.hour;
      final mins = s.elapsedSeconds ~/ 60;
      if (h >= 6 && h < 12) {
        map['morning'] = map['morning']! + mins;
      } else if (h >= 12 && h < 18) {
        map['afternoon'] = map['afternoon']! + mins;
      } else if (h >= 18) {
        map['evening'] = map['evening']! + mins;
      } else {
        map['night'] = map['night']! + mins;
      }
    }
    return map;
  }

  Future<String> exportBackupToFile() async {
    final jsonStr = await db.exportFullBackupJson();
    final dir = await getApplicationDocumentsDirectory();
    final stamp = DateTime.now()
        .toIso8601String()
        .replaceAll(':', '-')
        .split('.')
        .first;
    final outPath = p.join(dir.path, 'mongez_backup_$stamp.json');
    await File(outPath).writeAsString(jsonStr, flush: true);
    return outPath;
  }

  Future<void> importBackupFromFile(String filePath) async {
    final content = await File(filePath).readAsString();
    await db.importFullBackupJson(content);
    await _reloadAllFromDb();
    notifyListeners();
  }

  Future<String> exportDiagnosticLogs() => MongezLogger.exportToDocuments();

  @override
  void dispose() {
    _tickTimer?.cancel();
    _telemetryTimer?.cancel();
    _folderWatchTimer?.cancel();
    _alarmAutoStopTimer?.cancel();
    _clockAlarmCheckTimer?.cancel();
    timerNotifier.dispose();
    appearanceNotifier.dispose();
    for (final sub in _subs) {
      sub.cancel();
    }
    lanSync.stop();
    androidBridge.dispose();
    soundService.dispose();
    db.close();
    super.dispose();
  }
}
