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
import '../data/db/database_service.dart';
import '../data/models/models.dart';
import '../services/android_bridge.dart';
import '../services/lan_sync_service.dart';
import '../services/media_control_service.dart';
import '../services/sound_service.dart';
import '../services/sync_transport.dart';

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
    required this.initialized,
  });

  final String langCode;
  final ThemeMode themeMode;
  final AppVisualStyle visualStyle;
  final AccentColorPreset accentPreset;
  final CornerStyle? cornerStyle;
  final double textScale;
  final bool ambientEnabled;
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

/// High-performance, zero-lag AppController for Mongez (مُنجِز).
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
  LiveDropStyle liveDropStyle = LiveDropStyle.liquidDroplet;
  bool flowOvertimeEnabled = false;
  int overtimeSeconds = 0;
  AccentColorPreset accentPreset = AccentColorPreset.styleDefault;
  CornerStyle? cornerStyle;
  double textScale = 1.0;
  bool ambientEnabled = true;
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
  List<String> waVipChats = ['ماما', 'بابا', 'Mom', 'Dad'];
  List<String> recentWaChats = [];
  List<WhatsAppVipMessage> waMessages = [];

  // Pomodoro Alarm & Audio Settings
  bool alarmEnabled = true;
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

  // Focus Timer State
  String activeProfileId = 'deep';
  String? activeTaskId;
  FocusPhase focusPhase = FocusPhase.focus;
  bool isTimerRunning = false;
  int totalSeconds = 50 * 60;
  int secondsLeft = 50 * 60;
  int completedCycles = 0;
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
      initialized: initialized,
    );
  }

  // ---------- Initialization ----------
  Future<void> init({String? dbOverridePath, bool enableNetwork = true}) async {
    await db.init(overridePath: dbOverridePath);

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
      (d) => d.name == (settings['live_drop_style'] ?? 'liquidDroplet'),
      orElse: () => LiveDropStyle.liquidDroplet,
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
    dndDuringFocus = (settings['dnd_during_focus'] ?? '1') == '1';
    antiPickupDuringFocus = (settings['anti_pickup_during_focus'] ?? '1') == '1';
    autoStartBreak = (settings['auto_start_break'] ?? '1') == '1';
    autoStartNextFocus = (settings['auto_start_next_focus'] ?? '1') == '1';
    autoSpotifyOnFocus = (settings['auto_spotify_on_focus'] ?? '0') == '1';
    alarmEnabled = (settings['alarm_enabled'] ?? '1') == '1';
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
      } catch (_) {}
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
    _syncTimerNotifier();

    initialized = true;
    _syncAppearanceNotifier();
    notifyListeners();

    // Non-blocking background initialization so Android UI boots INSTANTLY with zero lag!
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
    // Ensure all enabled daily study alarms are scheduled via Android AlarmManager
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
    // Load installed apps off the main thread so startup stays 100% smooth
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

  // ---------- Real Pomodoro Alarm System ----------
  Future<void> setAlarmEnabled(bool v) async {
    alarmEnabled = v;
    notifyListeners();
    unawaited(db.setSetting('alarm_enabled', v ? '1' : '0'));
  }

  Future<void> setAlarmVibrate(bool v) async {
    alarmVibrate = v;
    notifyListeners();
    unawaited(db.setSetting('alarm_vibrate', v ? '1' : '0'));
  }

  Future<void> setAlarmTone(AlarmTone tone) async {
    alarmTone = tone;
    notifyListeners();
    unawaited(db.setSetting('alarm_tone', tone.name));
  }

  int _alarmIntId(String id) => id.hashCode & 0x7FFFFFFF;

  Future<void> addStudyAlarm(int hour, int minute, String label) async {
    final item = StudyAlarmItem(
      id: _genId('alm'),
      hour: hour,
      minute: minute,
      label: label.trim().isEmpty ? (isArabic ? 'وقت المذاكرة' : 'Study Session') : label.trim(),
    );
    studyAlarms = [...studyAlarms, item];
    notifyListeners();
    unawaited(_persistStudyAlarms());
    if (androidBridge.isSupported) {
      unawaited(androidBridge.scheduleDailyAlarm(
        id: _alarmIntId(item.id),
        hour: item.hour,
        minute: item.minute,
        label: item.label,
      ));
    }
  }

  Future<void> toggleStudyAlarm(String id) async {
    StudyAlarmItem? target;
    studyAlarms = studyAlarms.map((a) {
      if (a.id == id) {
        target = a.copyWith(enabled: !a.enabled);
        return target!;
      }
      return a;
    }).toList();
    notifyListeners();
    unawaited(_persistStudyAlarms());
    if (androidBridge.isSupported && target != null) {
      if (target!.enabled) {
        unawaited(androidBridge.scheduleDailyAlarm(
          id: _alarmIntId(target!.id),
          hour: target!.hour,
          minute: target!.minute,
          label: target!.label,
        ));
      } else {
        unawaited(androidBridge.cancelDailyAlarm(_alarmIntId(target!.id)));
      }
    }
  }

  Future<void> deleteStudyAlarm(String id) async {
    studyAlarms = studyAlarms.where((a) => a.id != id).toList();
    notifyListeners();
    unawaited(_persistStudyAlarms());
    if (androidBridge.isSupported) {
      unawaited(androidBridge.cancelDailyAlarm(_alarmIntId(id)));
    }
  }

  Future<void> _persistStudyAlarms() async {
    await db.setSetting(
      'study_alarms_json',
      jsonEncode(studyAlarms.map((a) => a.toJson()).toList()),
    );
  }

  void _startClockAlarmWatcher() {
    _clockAlarmCheckTimer?.cancel();
    _clockAlarmCheckTimer = Timer.periodic(const Duration(seconds: 20), (_) {
      final now = DateTime.now();
      final minuteKey = '${now.year}-${now.month}-${now.day} ${now.hour}:${now.minute}';
      if (minuteKey == _lastTriggeredAlarmMinute) return;
      for (final a in studyAlarms) {
        if (a.enabled && a.hour == now.hour && a.minute == now.minute) {
          _lastTriggeredAlarmMinute = minuteKey;
          triggerAlarm(
            headline: '⏰ ${a.formattedTime} · ${a.label}',
            detail: isArabic ? 'ميعاد جلستك اليومية — يلا نبدأ ننجز!' : 'Scheduled study alarm — time to lock in!',
          );
          break;
        }
      }
    });
  }

  Future<void> testAlarm() async {
    await triggerAlarm(
      headline: s.alarmTitle,
      detail: isArabic ? 'تجربة صوت واهتزاز منبّه مُنجِز' : 'Testing Mongez alarm tone & vibration',
      autoStopSeconds: 6,
    );
  }

  Future<void> triggerAlarm({
    required String headline,
    required String detail,
    int autoStopSeconds = 20,
  }) async {
    isAlarmRinging = true;
    alarmHeadline = headline;
    alarmDetail = detail;
    _syncTimerNotifier();
    notifyListeners();

    final useSystemRing = alarmTone == AlarmTone.systemPhoneAlarm;
    if (androidBridge.isSupported) {
      unawaited(androidBridge.triggerNativeAlarm(
        useSystemRingtone: useSystemRing,
        vibrate: alarmVibrate,
        title: headline,
        body: detail,
      ));
    }
    if (!useSystemRing || !androidBridge.isSupported) {
      unawaited(soundService.startAlarmLoop(alarmTone));
    }

    _alarmAutoStopTimer?.cancel();
    _alarmAutoStopTimer = Timer(Duration(seconds: autoStopSeconds), () {
      if (isAlarmRinging) {
        stopAlarm();
      }
    });
  }

  Future<void> stopAlarm() async {
    _alarmAutoStopTimer?.cancel();
    isAlarmRinging = false;
    alarmHeadline = '';
    alarmDetail = '';
    _syncTimerNotifier();
    notifyListeners();
    unawaited(soundService.stopAlarm());
    if (androidBridge.isSupported) {
      unawaited(androidBridge.stopNativeAlarm());
    }
  }

  Future<void> snoozeAlarmFiveMinutes() async {
    await stopAlarm();
    secondsLeft = 5 * 60;
    totalSeconds = 5 * 60;
    await startOrResumeFocus();
  }

  // ---------- Pomodoro & Focus Engine (Zero-Lag Ticker!) ----------
  Future<void> selectProfile(String profileId, {bool broadcast = true}) async {
    HapticFeedback.selectionClick();
    activeProfileId = profileId;
    final p = activeProfile;
    focusPhase = FocusPhase.focus;
    totalSeconds = p.focusMinutes * 60;
    secondsLeft = totalSeconds;
    isTimerRunning = false;
    _tickTimer?.cancel();
    dndDuringFocus = p.enableDnd;
    antiPickupDuringFocus = p.enablePickupShield;
    _syncTimerNotifier();
    notifyListeners();
    unawaited(db.setSetting('active_profile', profileId));
    unawaited(_pushRulesToAndroidNative());
    unawaited(_syncHomeWidgets());
    if (broadcast) _broadcastTimerState();
  }

  Future<void> setCustomTimerDurations(int focusMins, int breakMins) async {
    final custom = FocusProfile(
      id: 'custom',
      nameEn: 'Custom ($focusMins/$breakMins)',
      nameAr: 'مخصص ($focusMins/$breakMins)',
      focusMinutes: focusMins.clamp(1, 180),
      shortBreakMinutes: breakMins.clamp(1, 60),
      longBreakMinutes: (breakMins * 2).clamp(5, 60),
      cyclesBeforeLongBreak: 4,
      enableDnd: dndDuringFocus,
      enablePickupShield: antiPickupDuringFocus,
    );
    profiles = [
      ...profiles.where((p) => p.id != 'custom'),
      custom,
    ];
    await db.upsertProfile(custom);
    await selectProfile('custom');
  }

  Future<void> _pushForegroundNotification({required bool active}) async {
    if (!androidBridge.isSupported) return;
    if (!active) {
      await androidBridge.updateForegroundFocusNotification(
        active: false,
        title: '',
        subtitle: '',
      );
      return;
    }
    final endEpochMs = isTimerRunning
        ? DateTime.now().millisecondsSinceEpoch + (secondsLeft * 1000)
        : 0;
    final elapsedSeconds = (totalSeconds - secondsLeft).clamp(0, totalSeconds);
    final phaseTitle = focusPhase == FocusPhase.focus ? s.deepFocusLabel : s.breakLabel;
    await androidBridge.updateForegroundFocusNotification(
      active: true,
      title: '${s.appName} · $phaseTitle',
      subtitle: '${formatTime(secondsLeft)} · ${activeTask?.title ?? s.appTagline}',
      endEpochMs: endEpochMs,
      totalSeconds: totalSeconds,
      elapsedSeconds: elapsedSeconds,
      isRunning: isTimerRunning,
    );
  }

  Future<void> _pushLiveDropOverlay({required bool active}) async {
    if (!androidBridge.isSupported) return;
    if (!active || !liveDropEnabled) {
      await androidBridge.updateLiveDrop(
        active: false,
        style: liveDropStyle.name,
        title: '',
        task: '',
      );
      return;
    }
    final endEpochMs = isTimerRunning
        ? DateTime.now().millisecondsSinceEpoch + (secondsLeft * 1000)
        : 0;
    final phaseTitle = focusPhase == FocusPhase.focus ? s.deepFocusLabel : s.breakLabel;
    await androidBridge.updateLiveDrop(
      active: true,
      style: liveDropStyle.name,
      title: phaseTitle,
      task: activeTask?.title ?? s.appTagline,
      endEpochMs: endEpochMs,
      secondsLeft: secondsLeft,
      totalSeconds: totalSeconds,
      isRunning: isTimerRunning,
    );
  }

  Future<void> _syncHomeWidgets() async {
    if (!androidBridge.isSupported) return;
    final openTasks = tasks
        .where((t) => !t.isCompleted)
        .take(5)
        .map((t) => '${t.priorityLabel} · ${t.title}')
        .toList();
    final doneCount = tasks.where((t) => t.isCompleted).length;
    final phaseLabel = focusPhase == FocusPhase.focus
        ? (isTimerRunning ? s.deepFocusLabel : s.readyLabel)
        : s.breakLabel;
    final progressPct = (timerNotifier.value.progress * 100).round();
    final latestVip = waMessages.isNotEmpty
        ? '💬 ${waMessages.first.chatName}: ${waMessages.first.body}'
        : (isArabic ? '💬 واتساب VIP · جاهز لرسائلك المهمة' : '💬 WhatsApp VIP · Ready');
    final heat = heatmap84Days;
    int weekMask = 0;
    for (int i = 0; i < 7; i++) {
      if (heat[heat.length - 7 + i] > 0) weekMask |= (1 << i);
    }
    await androidBridge.updateHomeWidgets(
      timerText: overtimeSeconds > 0 ? '+${formatTime(overtimeSeconds)}' : formatTime(secondsLeft),
      phaseLabel: phaseLabel,
      activeTask: activeTask?.title ?? s.appTagline,
      tasks: openTasks,
      doneCount: doneCount,
      totalCount: tasks.length,
      isRunning: isTimerRunning,
      progressPct: progressPct,
      streakDays: currentStreakDays,
      deepMinutes: todayDeepMinutes,
      mutedCount: mutedAppsCount,
      latestVip: latestVip,
      weekMask: weekMask,
    );
  }

  Future<void> startOrResumeFocus({bool broadcast = true}) async {
    if (isTimerRunning) return;
    HapticFeedback.mediumImpact();
    if (isAlarmRinging) await stopAlarm();

    isTimerRunning = true;
    _sessionStartedAt ??= DateTime.now();

    if (focusPhase == FocusPhase.focus) {
      if (localRole == DeviceRole.tablet) {
        isTabletDeskMode = true;
      }
      if (autoSpotifyOnFocus && selectedSpotifyPlaylist != null) {
        unawaited(mediaControl.openSpotifyUri(selectedSpotifyPlaylist!.uriOrUrl));
      }
      if (androidBridge.isSupported) {
        unawaited(_pushRulesToAndroidNative());
        if (dndDuringFocus) {
          unawaited(androidBridge.setDndEnabled(true));
        }
      }
    }

    if (androidBridge.isSupported) {
      unawaited(_pushForegroundNotification(active: true));
      unawaited(_pushLiveDropOverlay(active: true));
      unawaited(_syncHomeWidgets());
    }

    _syncTimerNotifier();
    _startTicker();
    if (broadcast) _broadcastTimerState();
    notifyListeners();
  }

  Future<void> pauseFocus({bool broadcast = true}) async {
    if (!isTimerRunning) return;
    HapticFeedback.lightImpact();
    isTimerRunning = false;
    _tickTimer?.cancel();
    _syncTimerNotifier();
    if (androidBridge.isSupported) {
      unawaited(_pushRulesToAndroidNative());
      unawaited(_pushForegroundNotification(active: true));
      unawaited(_pushLiveDropOverlay(active: true));
      unawaited(_syncHomeWidgets());
    }
    if (broadcast) _broadcastTimerState();
    notifyListeners();
  }

  Future<void> extendFiveMinutes({bool broadcast = true}) async {
    HapticFeedback.selectionClick();
    secondsLeft += 5 * 60;
    totalSeconds += 5 * 60;
    _syncTimerNotifier();
    if (androidBridge.isSupported) {
      if (isTimerRunning) {
        unawaited(_pushForegroundNotification(active: true));
        unawaited(_pushLiveDropOverlay(active: true));
      }
      unawaited(_syncHomeWidgets());
    }
    if (broadcast) _broadcastTimerState();
  }

  Future<void> endFocusSession({
    String interruptionReason = '',
    bool completed = false,
    bool broadcast = true,
  }) async {
    _tickTimer?.cancel();
    final wasFocus = focusPhase == FocusPhase.focus;
    final wasCompleted = completed || overtimeSeconds > 0;
    final elapsed = (totalSeconds - secondsLeft).clamp(0, totalSeconds) + overtimeSeconds;
    overtimeSeconds = 0;

    if (wasFocus && _sessionStartedAt != null && elapsed >= 60) {
      final task = activeTask;
      final rec = FocusSessionRecord(
        id: _genId('ses'),
        taskId: task?.id,
        taskTitle: task?.title ?? '',
        tag: task?.tag ?? '#Focus',
        profileId: activeProfileId,
        plannedSeconds: totalSeconds,
        elapsedSeconds: elapsed,
        completed: wasCompleted,
        distractionsBlocked: _sessionDistractions,
        pickupAttempts: _sessionPickups,
        interruptionReason: interruptionReason,
        startedAt: _sessionStartedAt!,
        endedAt: DateTime.now(),
      );
      sessions = [rec, ...sessions];
      unawaited(db.insertFocusSession(rec));

      if (wasCompleted && task != null) {
        unawaited(updateTask(task.copyWith(donePomodoros: task.donePomodoros + 1)));
      }
      if (broadcast) {
        unawaited(_broadcast('session_logged', rec.toMap()));
      }
    }

    isTimerRunning = false;
    _sessionStartedAt = null;
    _sessionDistractions = 0;
    _sessionPickups = 0;
    isPhoneVaultOpen = false;

    if (wasCompleted && wasFocus) {
      completedCycles++;
      final isLong = completedCycles % activeProfile.cyclesBeforeLongBreak == 0;
      focusPhase = isLong ? FocusPhase.longBreak : FocusPhase.shortBreak;
      totalSeconds =
          (isLong ? activeProfile.longBreakMinutes : activeProfile.shortBreakMinutes) *
              60;
      secondsLeft = totalSeconds;
      if (autoSpotifyOnFocus) {
        unawaited(mediaControl.sendMediaPlayPause(forcePlay: false));
      }
      if (alarmEnabled) {
        unawaited(triggerAlarm(
          headline: s.alarmFocusDoneTitle,
          detail: s.alarmFocusDoneBody,
        ));
      } else {
        unawaited(soundService.playCompletionChime());
      }
      showBanner(s.focusBreak);

      if (autoStartBreak) {
        isTimerRunning = true;
        _startTicker();
      }
    } else if (completed && !wasFocus) {
      focusPhase = FocusPhase.focus;
      totalSeconds = activeProfile.focusMinutes * 60;
      secondsLeft = totalSeconds;
      if (alarmEnabled) {
        unawaited(triggerAlarm(
          headline: s.alarmBreakDoneTitle,
          detail: s.alarmBreakDoneBody,
        ));
      } else {
        unawaited(soundService.playCompletionChime());
      }
      if (autoStartNextFocus) {
        _syncTimerNotifier();
        if (broadcast) _broadcastTimerState();
        notifyListeners();
        await startOrResumeFocus(broadcast: broadcast);
        return;
      }
    } else {
      focusPhase = FocusPhase.focus;
      totalSeconds = activeProfile.focusMinutes * 60;
      secondsLeft = totalSeconds;
    }

    if (androidBridge.isSupported) {
      unawaited(_pushRulesToAndroidNative());
      if (dndDuringFocus && focusPhase != FocusPhase.focus) {
        unawaited(androidBridge.setDndEnabled(false));
      }
      if (isTimerRunning) {
        unawaited(_pushForegroundNotification(active: true));
        unawaited(_pushLiveDropOverlay(active: true));
      } else {
        if (dndDuringFocus) {
          unawaited(androidBridge.setDndEnabled(false));
        }
        unawaited(_pushForegroundNotification(active: false));
        unawaited(_pushLiveDropOverlay(active: false));
      }
      unawaited(_syncHomeWidgets());
    }

    _syncTimerNotifier();
    if (broadcast) _broadcastTimerState();
    notifyListeners();
  }

  void _startTicker() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!isTimerRunning) return;
      if (secondsLeft > 0) {
        secondsLeft--;
        _syncTimerNotifier();
        if (androidBridge.isSupported && secondsLeft % 30 == 0) {
          unawaited(_pushForegroundNotification(active: true));
        }
        if (androidBridge.isSupported && secondsLeft % 60 == 0) {
          unawaited(_syncHomeWidgets());
        }
      } else if (focusPhase == FocusPhase.focus && flowOvertimeEnabled) {
        if (overtimeSeconds == 0) {
          unawaited(soundService.playCompletionChime());
          showBanner(isArabic ? 'دخلت وضع الانغماس (Flow Overtime) ✨ كمّل براحتك!' : 'Flow State Overtime active ✨ Extra deep work is being logged!');
        }
        overtimeSeconds++;
        _syncTimerNotifier();
      } else {
        await endFocusSession(completed: true);
      }
    });
  }

  static String formatTime(int secs) {
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // ---------- Tasks, Subtasks, Parking Lot & Habits (Optimistic 0ms Updates!) ----------
  Future<void> addTask({
    required String title,
    String tag = '#CSE',
    int priority = 1,
    int estPomodoros = 2,
    String notesMd = '',
    String timeSlot = '',
    bool broadcast = true,
  }) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    String resolvedTag = tag;
    int resolvedPriority = priority;
    final tagMatch = RegExp(r'#[\w\u0600-\u06FF]+').firstMatch(trimmed);
    if (tagMatch != null) resolvedTag = tagMatch.group(0)!;
    final prioMatch = RegExp(r'!p([0-3])', caseSensitive: false).firstMatch(trimmed);
    if (prioMatch != null) resolvedPriority = int.parse(prioMatch.group(1)!);

    final now = DateTime.now();
    final task = TaskItem(
      id: _genId('tsk'),
      title: trimmed,
      notesMd: notesMd,
      tag: resolvedTag,
      priority: resolvedPriority,
      estPomodoros: estPomodoros.clamp(1, 20),
      timeSlot: timeSlot,
      createdAt: now,
      updatedAt: now,
    );
    tasks = _sortedTasks([task, ...tasks]);
    activeTaskId ??= task.id;
    notifyListeners();
    unawaited(db.upsertTask(task));
    unawaited(_syncHomeWidgets());
    if (broadcast) unawaited(_broadcast('task_upsert', task.toSyncJson()));
  }

  List<TaskItem> _sortedTasks(List<TaskItem> list) {
    final copy = [...list];
    copy.sort((a, b) {
      if (a.isCompleted != b.isCompleted) return a.isCompleted ? 1 : -1;
      if (a.priority != b.priority) return a.priority.compareTo(b.priority);
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return copy;
  }

  Future<void> updateTask(TaskItem updated, {bool broadcast = true}) async {
    final withTs = updated.copyWith(updatedAt: DateTime.now());
    final idx = tasks.indexWhere((t) => t.id == withTs.id);
    if (idx >= 0) {
      final copy = [...tasks];
      copy[idx] = withTs;
      tasks = _sortedTasks(copy);
    } else {
      tasks = _sortedTasks([withTs, ...tasks]);
    }
    notifyListeners();
    unawaited(db.upsertTask(withTs));
    unawaited(_syncHomeWidgets());
    if (broadcast) unawaited(_broadcast('task_upsert', withTs.toSyncJson()));
  }

  Future<void> toggleTaskCompleted(String taskId) async {
    HapticFeedback.lightImpact();
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx < 0) return;
    final t = tasks[idx];
    await updateTask(t.copyWith(isCompleted: !t.isCompleted));
  }

  Future<void> deleteTask(String taskId, {bool broadcast = true}) async {
    tasks = tasks.where((t) => t.id != taskId).toList();
    if (activeTaskId == taskId) activeTaskId = null;
    notifyListeners();
    unawaited(db.deleteTask(taskId));
    unawaited(_syncHomeWidgets());
    if (broadcast) unawaited(_broadcast('task_delete', {'id': taskId}));
  }

  void setActiveTask(String? taskId, {bool broadcast = true}) {
    HapticFeedback.selectionClick();
    activeTaskId = taskId;
    unawaited(_syncHomeWidgets());
    if (broadcast) _broadcastTimerState();
    notifyListeners();
  }

  Future<void> addSubtask(String taskId, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx < 0) return;
    final task = tasks[idx];
    final next = [
      ...task.subtasks,
      SubtaskItem(
        id: _genId('sub'),
        taskId: taskId,
        title: trimmed,
        sortOrder: task.subtasks.length,
      ),
    ];
    await updateTask(task.copyWith(subtasks: next));
  }

  Future<void> toggleSubtask(String taskId, String subId) async {
    HapticFeedback.selectionClick();
    final idx = tasks.indexWhere((t) => t.id == taskId);
    if (idx < 0) return;
    final task = tasks[idx];
    final next = task.subtasks
        .map((s) => s.id == subId ? s.copyWith(isDone: !s.isDone) : s)
        .toList();
    await updateTask(task.copyWith(subtasks: next));
  }

  Future<void> addParkingNote(String content, {bool broadcast = true}) async {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return;
    final note = ParkingNote(
      id: _genId('prk'),
      content: trimmed,
      createdAt: DateTime.now(),
    );
    parkingNotes = [note, ...parkingNotes];
    notifyListeners();
    unawaited(db.upsertParkingNote(note));
    if (broadcast) unawaited(_broadcast('parking_upsert', note.toMap()));
  }

  Future<void> deleteParkingNote(String id, {bool broadcast = true}) async {
    parkingNotes = parkingNotes.where((n) => n.id != id).toList();
    notifyListeners();
    unawaited(db.deleteParkingNote(id));
    if (broadcast) unawaited(_broadcast('parking_delete', {'id': id}));
  }

  Future<void> convertParkingToTask(ParkingNote note) async {
    await addTask(title: note.content, tag: '#Inbox', priority: 2);
    await deleteParkingNote(note.id);
  }

  Future<void> addHabit(String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;
    final habit = DailyHabit(id: _genId('hab'), title: trimmed);
    habits = [...habits, habit];
    notifyListeners();
    unawaited(db.upsertHabit(habit));
  }

  Future<void> toggleHabitToday(String habitId) async {
    HapticFeedback.selectionClick();
    final idx = habits.indexWhere((h) => h.id == habitId);
    if (idx < 0) return;
    final h = habits[idx];
    final key = _dateKey(DateTime.now());
    final dates = [...h.completedDates];
    if (dates.contains(key)) {
      dates.remove(key);
    } else {
      dates.add(key);
    }
    final updated = h.copyWith(completedDates: dates);
    final copy = [...habits];
    copy[idx] = updated;
    habits = copy;
    notifyListeners();
    unawaited(db.upsertHabit(updated));
  }

  Future<void> deleteHabit(String habitId) async {
    habits = habits.where((h) => h.id != habitId).toList();
    notifyListeners();
    unawaited(db.deleteHabit(habitId));
  }

  // ---------- Android Native Shield & Remote Phone Control ----------
  Future<void> refreshAndroidStatus() async {
    if (!androidBridge.isSupported) return;
    androidStatus = await androidBridge.getDeviceStatus();
    remotePhoneDnd = androidStatus.isDndActive;
    notifyListeners();
  }

  Future<void> syncInstalledAndroidApps() async {
    if (!androidBridge.isSupported) return;
    final installed = await androidBridge.getInstalledApps();
    if (installed.isEmpty) return;

    final existingByPkg = {for (final a in managedApps) a.packageName: a};
    final merged = installed.map((app) {
      final prev = existingByPkg[app.packageName];
      if (prev != null) {
        return prev.copyWith(appLabel: app.appLabel, category: app.category);
      }
      return app;
    }).toList();

    managedApps = _sortedApps(merged);
    notifyListeners();
    unawaited(db.upsertManagedApps(managedApps));
    unawaited(_broadcast('installed_apps_sync', {
      'apps': managedApps.map((a) => a.toMap()).toList(),
    }));
  }

  List<ManagedApp> _sortedApps(List<ManagedApp> list) {
    final copy = [...list];
    copy.sort((a, b) {
      if (a.isMuted != b.isMuted) return a.isMuted ? -1 : 1;
      if (a.blockedCount != b.blockedCount) return b.blockedCount.compareTo(a.blockedCount);
      return a.appLabel.toLowerCase().compareTo(b.appLabel.toLowerCase());
    });
    return copy;
  }

  Future<void> addCustomAppRule(String packageName, String appLabel) async {
    final pkg = packageName.trim();
    final lbl = appLabel.trim();
    if (pkg.isEmpty || lbl.isEmpty) return;
    final app = ManagedApp(
      packageName: pkg,
      appLabel: lbl,
      category: 'Custom',
      isMuted: true,
    );
    managedApps = _sortedApps([
      ...managedApps.where((a) => a.packageName != pkg),
      app,
    ]);
    notifyListeners();
    unawaited(db.upsertManagedApp(app));
    unawaited(_pushRulesToAndroidNative());
    unawaited(_broadcast('remote_app_rule', app.toMap()));
  }

  Future<void> toggleAppMuted(String packageName, {bool broadcast = true}) async {
    HapticFeedback.lightImpact();
    final idx = managedApps.indexWhere((a) => a.packageName == packageName);
    if (idx < 0) return;
    final updated = managedApps[idx].copyWith(isMuted: !managedApps[idx].isMuted);
    final copy = [...managedApps];
    copy[idx] = updated;
    managedApps = copy; // Keep visual scroll position stable without jumping!
    notifyListeners();
    unawaited(db.upsertManagedApp(updated));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('remote_app_rule', updated.toMap()));
    }
  }

  Future<void> toggleAppVip(String packageName, {bool broadcast = true}) async {
    HapticFeedback.selectionClick();
    final idx = managedApps.indexWhere((a) => a.packageName == packageName);
    if (idx < 0) return;
    final cur = managedApps[idx];
    final nextVip = !cur.isVip;
    final updated = cur.copyWith(isVip: nextVip, isMuted: nextVip ? false : cur.isMuted);
    final copy = [...managedApps];
    copy[idx] = updated;
    managedApps = copy;
    notifyListeners();
    unawaited(db.upsertManagedApp(updated));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('remote_app_rule', updated.toMap()));
    }
  }

  Future<void> muteAllSocialApps() async {
    HapticFeedback.mediumImpact();
    const socialHints = [
      'whatsapp', 'instagram', 'facebook', 'tiktok', 'musically',
      'snapchat', 'twitter', 'x.android', 'youtube', 'reddit',
      'telegram', 'messenger', 'orca', 'discord',
    ];
    final updatedList = managedApps.map((a) {
      final low = '${a.packageName} ${a.appLabel}'.toLowerCase();
      final isSocial = socialHints.any(low.contains);
      if (isSocial && !a.isVip) return a.copyWith(isMuted: true);
      return a;
    }).toList();

    managedApps = _sortedApps(updatedList);
    notifyListeners();
    unawaited(db.upsertManagedApps(managedApps));
    unawaited(_pushRulesToAndroidNative());
    unawaited(_broadcast('installed_apps_sync', {
      'apps': managedApps.map((a) => a.toMap()).toList(),
    }));
  }

  Future<void> allowAllApps() async {
    HapticFeedback.lightImpact();
    managedApps = managedApps.map((a) => a.copyWith(isMuted: false)).toList();
    notifyListeners();
    unawaited(db.upsertManagedApps(managedApps));
    unawaited(_pushRulesToAndroidNative());
    unawaited(_broadcast('installed_apps_sync', {
      'apps': managedApps.map((a) => a.toMap()).toList(),
    }));
  }

  Future<void> setVipKeywords(String keywords, {bool broadcast = true}) async {
    vipKeywords = keywords;
    notifyListeners();
    unawaited(db.setSetting('vip_keywords', keywords));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('vip_keywords_sync', {'keywords': keywords}));
    }
  }

  Future<void> setDndDuringFocus(bool enabled) async {
    dndDuringFocus = enabled;
    notifyListeners();
    unawaited(db.setSetting('dnd_during_focus', enabled ? '1' : '0'));
  }

  Future<void> setAntiPickupDuringFocus(bool enabled) async {
    antiPickupDuringFocus = enabled;
    notifyListeners();
    unawaited(db.setSetting('anti_pickup_during_focus', enabled ? '1' : '0'));
    unawaited(_pushRulesToAndroidNative());
  }

  Future<void> togglePhoneDndNow({bool? forceValue, bool broadcast = true}) async {
    HapticFeedback.lightImpact();
    final next = forceValue ?? !remotePhoneDnd;
    remotePhoneDnd = next;
    notifyListeners();
    if (androidBridge.isSupported) {
      await androidBridge.setDndEnabled(next);
      await refreshAndroidStatus();
    }
    if (broadcast) {
      unawaited(_broadcast('remote_dnd', {'enabled': next}));
    }
  }

  Future<void> markAllQuarantinedRead() async {
    quarantined = quarantined.map((q) => q.copyWith(isRead: true)).toList();
    notifyListeners();
    unawaited(db.markAllQuarantinedRead());
  }

  Future<void> _pushRulesToAndroidNative() async {
    if (!androidBridge.isSupported) return;
    final muted = managedApps
        .where((a) => a.isMuted && !a.isVip)
        .map((a) => a.packageName)
        .toList();
    final vips = vipKeywords
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    await androidBridge.syncShieldRules(
      mutedPackages: muted,
      vipKeywords: vips,
      waVipChats: waVipChats,
      focusActive: isTimerRunning && focusPhase == FocusPhase.focus,
      antiPickupEnabled: antiPickupDuringFocus,
    );
  }

  // ---------- VIP WhatsApp Chats (Read & Reply Inside Mongez) ----------
  Future<void> refreshRecentWaChats() async {
    if (!androidBridge.isSupported) return;
    recentWaChats = await androidBridge.getRecentWaChats();
    notifyListeners();
  }

  Future<String?> pickContactAndAddWaVip() async {
    final name = await androidBridge.pickContactName();
    if (name != null && name.isNotEmpty) {
      await addWaVipChat(name);
      showBanner(isArabic ? 'تم إضافة "$name" لمحادثات واتساب VIP ✓' : 'Added "$name" to WhatsApp VIP ✓');
    }
    return name;
  }

  Future<void> addWaVipChat(String name, {bool broadcast = true}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    if (waVipChats.any((c) => c.toLowerCase() == trimmed.toLowerCase())) return;
    waVipChats = [...waVipChats, trimmed];
    notifyListeners();
    unawaited(db.setSetting('wa_vip_chats', waVipChats.join(', ')));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('wa_vip_chats_sync', {'chats': waVipChats}));
    }
  }

  Future<void> removeWaVipChat(String name, {bool broadcast = true}) async {
    waVipChats = waVipChats.where((c) => c != name).toList();
    notifyListeners();
    unawaited(db.setSetting('wa_vip_chats', waVipChats.join(', ')));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('wa_vip_chats_sync', {'chats': waVipChats}));
    }
  }

  Future<void> clearWaChat(String chatName) async {
    waMessages = waMessages.where((m) => m.chatName != chatName).toList();
    notifyListeners();
    unawaited(db.clearWaMessagesForChat(chatName));
  }

  Future<bool> replyToWaChat(String chatName, String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return false;
    bool sent = false;
    if (androidBridge.isSupported) {
      sent = await androidBridge.replyWhatsAppChat(chatName, trimmed);
    } else if (onlineDeviceIds.isNotEmpty) {
      await _broadcast('wa_remote_reply', {'chatName': chatName, 'text': trimmed});
      sent = true;
    }

    final outgoing = WhatsAppVipMessage(
      id: _genId('wa'),
      chatName: chatName,
      sender: isArabic ? 'أنا' : 'Me',
      body: trimmed,
      isFromMe: true,
      canReply: true,
      receivedAt: DateTime.now(),
    );
    waMessages = [outgoing, ...waMessages.take(249)];
    notifyListeners();
    unawaited(db.insertWaMessage(outgoing));
    unawaited(_broadcast('wa_vip_message', outgoing.toMap()));
    return sent;
  }

  Future<void> _drainPendingWaMessages() async {
    final pending = await androidBridge.drainPendingWaMessages();
    for (final msg in pending) {
      await _onLocalWaVipMessage(msg);
    }
  }

  Future<void> _onLocalWaVipMessage(WhatsAppVipMessage msg) async {
    if (waMessages.any((m) => m.id == msg.id)) return;
    waMessages = [msg, ...waMessages.take(249)];
    notifyListeners();
    unawaited(db.insertWaMessage(msg));
    unawaited(_broadcast('wa_vip_message', msg.toMap()));
  }

  void _onOpenDeepFocusVault(String appLabel) {
    if (appLabel.isNotEmpty) {
      lockedBlockedAppName = appLabel;
      pickupAlertAppName = appLabel;
      _sessionPickups++;
    }
    isPhoneVaultOpen = true;
    notifyListeners();
  }

  void _onNotifTimerAction(String action) {
    switch (action) {
      case 'pause':
        unawaited(pauseFocus());
        break;
      case 'resume':
        unawaited(startOrResumeFocus());
        break;
      case 'stop':
        unawaited(endFocusSession(completed: false));
        break;
      case 'extend_5':
        unawaited(extendFiveMinutes());
        break;
      case 'toggle_timer':
        if (isTimerRunning) {
          unawaited(pauseFocus());
        } else {
          unawaited(startOrResumeFocus());
        }
        break;
      case 'complete_top_task':
        final open = tasks.where((t) => !t.isCompleted).toList();
        if (open.isNotEmpty) {
          unawaited(toggleTaskCompleted(open.first.id));
        }
        break;
    }
  }

  Future<void> _drainMissedQuarantined() async {
    final pending = await androidBridge.drainPendingQuarantined();
    for (final item in pending) {
      await _onLocalQuarantined(item);
    }
  }

  Future<void> _onLocalQuarantined(QuarantinedNotification item) async {
    quarantined = [item, ...quarantined.take(199)];
    _sessionDistractions++;

    final idx = managedApps.indexWhere((a) => a.packageName == item.packageName);
    if (idx >= 0) {
      final updated =
          managedApps[idx].copyWith(blockedCount: managedApps[idx].blockedCount + 1);
      final copy = [...managedApps];
      copy[idx] = updated;
      managedApps = copy;
      unawaited(db.upsertManagedApp(updated));
    }
    notifyListeners();
    unawaited(db.insertQuarantined(item));
    unawaited(_broadcast('quarantine_event', item.toMap()));
  }

  void _onLocalBlockedAppOpened(String appLabel) {
    _sessionPickups++;
    pickupAlertAppName = appLabel;
    notifyListeners();
  }

  // ---------- LAN Multi-Device Sync ----------
  Future<void> _initLanSync() async {
    lanSync.onNewDevicePaired = (device) async {
      await db.upsertDevice(device);
      pairedDevices = await db.getDevices();
      lanSync.updatePairedDevices(pairedDevices);
      notifyListeners();
    };

    _subs.add(lanSync.discoveredPeers.listen((peers) {
      discoveredPeers = peers;
      notifyListeners();
    }));

    _subs.add(lanSync.onlineDeviceIds.listen((online) {
      final newlyOnline = online.difference(onlineDeviceIds);
      onlineDeviceIds = online;
      if (newlyOnline.isNotEmpty) {
        _pushFullStateSnapshot();
      }
      notifyListeners();
    }));

    _subs.add(lanSync.incomingMessages.listen(_handleSyncEnvelope));

    await lanSync.start(
      localDeviceId: localDeviceId,
      localDeviceName: localDeviceName,
      localRole: localRole,
      pairedDevices: pairedDevices,
    );

    _telemetryTimer?.cancel();
    _telemetryTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      if (androidBridge.isSupported && onlineDeviceIds.isNotEmpty) {
        await refreshAndroidStatus();
        unawaited(_broadcast('device_telemetry', {
          'batteryLevel': androidStatus.batteryLevel,
          'isCharging': androidStatus.isCharging,
          'isDndActive': androidStatus.isDndActive,
        }));
      }
    });
  }

  Future<bool> pairWithDevice({
    required String host,
    required int port,
    required String pin,
  }) async {
    final paired = await lanSync.pairWithHost(
      host: host.trim(),
      port: port,
      pin: pin.trim(),
      localDeviceId: localDeviceId,
      localDeviceName: localDeviceName,
      localRole: localRole,
    );
    if (paired == null) return false;

    await db.upsertDevice(paired);
    pairedDevices = await db.getDevices();
    lanSync.updatePairedDevices(pairedDevices);
    notifyListeners();
    return true;
  }

  Future<void> removePairedDevice(String id) async {
    pairedDevices = pairedDevices.where((d) => d.id != id).toList();
    lanSync.updatePairedDevices(pairedDevices);
    notifyListeners();
    unawaited(db.deleteDevice(id));
  }

  Future<void> _broadcast(String type, Map<String, dynamic> payload) async {
    if (!lanSync.isRunning || onlineDeviceIds.isEmpty) return;
    await lanSync.broadcast(SyncEnvelope(
      type: type,
      senderId: localDeviceId,
      timestamp: DateTime.now().millisecondsSinceEpoch,
      payload: payload,
    ));
  }

  void _broadcastTimerState() {
    unawaited(_broadcast('timer_state', {
      'profileId': activeProfileId,
      'taskId': activeTaskId,
      'phase': focusPhase.name,
      'running': isTimerRunning,
      'totalSeconds': totalSeconds,
      'secondsLeft': secondsLeft,
      'cycles': completedCycles,
    }));
  }

  void _pushFullStateSnapshot() {
    _broadcastTimerState();
    unawaited(_broadcast('tasks_snapshot', {
      'tasks': tasks.map((t) => t.toSyncJson()).toList(),
    }));
    if (androidBridge.isSupported && managedApps.isNotEmpty) {
      unawaited(_broadcast('installed_apps_sync', {
        'apps': managedApps.map((a) => a.toMap()).toList(),
      }));
      unawaited(_broadcast('device_telemetry', {
        'batteryLevel': androidStatus.batteryLevel,
        'isCharging': androidStatus.isCharging,
        'isDndActive': androidStatus.isDndActive,
      }));
    }
    unawaited(_broadcast('wa_vip_chats_sync', {'chats': waVipChats}));
  }

  Future<void> _handleSyncEnvelope(SyncEnvelope env) async {
    final p = env.payload;
    switch (env.type) {
      case 'timer_state':
        activeProfileId = (p['profileId'] as String?) ?? activeProfileId;
        activeTaskId = p['taskId'] as String?;
        focusPhase = FocusPhase.values.firstWhere(
          (e) => e.name == p['phase'],
          orElse: () => FocusPhase.focus,
        );
        totalSeconds = (p['totalSeconds'] as int?) ?? totalSeconds;
        secondsLeft = (p['secondsLeft'] as int?) ?? secondsLeft;
        completedCycles = (p['cycles'] as int?) ?? completedCycles;
        _syncTimerNotifier();
        final shouldRun = p['running'] == true;
        if (shouldRun && !isTimerRunning) {
          await startOrResumeFocus(broadcast: false);
        } else if (!shouldRun && isTimerRunning) {
          await pauseFocus(broadcast: false);
        } else {
          notifyListeners();
        }
        break;

      case 'task_upsert':
        final incoming = TaskItem.fromMap(p);
        await updateTask(incoming, broadcast: false);
        break;

      case 'task_delete':
        final id = p['id'] as String?;
        if (id != null) await deleteTask(id, broadcast: false);
        break;

      case 'tasks_snapshot':
        final list = (p['tasks'] as List?) ?? const [];
        for (final raw in list) {
          final incoming = TaskItem.fromMap(Map<String, dynamic>.from(raw as Map));
          final localIdx = tasks.indexWhere((t) => t.id == incoming.id);
          if (localIdx < 0 || incoming.updatedAt.isAfter(tasks[localIdx].updatedAt)) {
            await db.upsertTask(incoming);
          }
        }
        tasks = await db.getTasks();
        notifyListeners();
        break;

      case 'parking_upsert':
        final note = ParkingNote.fromMap(p);
        parkingNotes = [note, ...parkingNotes.where((n) => n.id != note.id)];
        notifyListeners();
        unawaited(db.upsertParkingNote(note));
        break;

      case 'parking_delete':
        final id = p['id'] as String?;
        if (id != null) await deleteParkingNote(id, broadcast: false);
        break;

      case 'remote_app_rule':
        final app = ManagedApp.fromMap(p);
        final idx = managedApps.indexWhere((a) => a.packageName == app.packageName);
        if (idx >= 0) {
          final copy = [...managedApps];
          copy[idx] = app;
          managedApps = copy;
        } else {
          managedApps = _sortedApps([...managedApps, app]);
        }
        notifyListeners();
        unawaited(db.upsertManagedApp(app));
        unawaited(_pushRulesToAndroidNative());
        break;

      case 'installed_apps_sync':
        final list = (p['apps'] as List?) ?? const [];
        final apps = list
            .map((e) => ManagedApp.fromMap(Map<String, dynamic>.from(e as Map)))
            .toList();
        managedApps = _sortedApps(apps);
        notifyListeners();
        unawaited(db.upsertManagedApps(managedApps));
        unawaited(_pushRulesToAndroidNative());
        break;

      case 'vip_keywords_sync':
        final kw = p['keywords'] as String?;
        if (kw != null) await setVipKeywords(kw, broadcast: false);
        break;

      case 'remote_dnd':
        final enabled = p['enabled'] == true;
        await togglePhoneDndNow(forceValue: enabled, broadcast: false);
        break;

      case 'quarantine_event':
        final q = QuarantinedNotification.fromMap(p);
        quarantined = [q, ...quarantined.take(199)];
        notifyListeners();
        unawaited(db.insertQuarantined(q));
        break;

      case 'session_logged':
        final rec = FocusSessionRecord.fromMap(p);
        sessions = [rec, ...sessions];
        notifyListeners();
        unawaited(db.insertFocusSession(rec));
        break;

      case 'device_telemetry':
        final idx = pairedDevices.indexWhere((d) => d.id == env.senderId);
        if (idx >= 0) {
          final updated = pairedDevices[idx].copyWith(
            batteryLevel: (p['batteryLevel'] as int?) ?? -1,
            isCharging: p['isCharging'] == true,
            isDndActive: p['isDndActive'] == true,
            lastSeenAt: DateTime.now(),
          );
          final copy = [...pairedDevices];
          copy[idx] = updated;
          pairedDevices = copy;
          if (updated.role == DeviceRole.phone) {
            remotePhoneDnd = updated.isDndActive;
          }
          notifyListeners();
          unawaited(db.upsertDevice(updated));
        }
        break;

      case 'study_note_upsert':
        await _receiveSyncedStudyNote(p);
        break;

      case 'study_note_delete':
        final id = p['id'] as String?;
        if (id != null) await deleteStudyNote(id, broadcast: false);
        break;

      case 'canvas_stroke':
        final noteId = p['noteId'] as String?;
        final rawStroke = p['stroke'];
        if (noteId != null && rawStroke is Map) {
          final stroke = CanvasStroke.fromJson(Map<String, dynamic>.from(rawStroke));
          await appendStrokeToNote(noteId, stroke, broadcast: false);
        }
        break;

      case 'wa_vip_message':
        final msg = WhatsAppVipMessage.fromMap(p);
        if (!waMessages.any((m) => m.id == msg.id)) {
          waMessages = [msg, ...waMessages.take(249)];
          notifyListeners();
          unawaited(db.insertWaMessage(msg));
        }
        break;

      case 'wa_vip_chats_sync':
        final list = (p['chats'] as List?)?.map((e) => e.toString()).toList();
        if (list != null) {
          waVipChats = list;
          notifyListeners();
          unawaited(db.setSetting('wa_vip_chats', waVipChats.join(', ')));
          unawaited(_pushRulesToAndroidNative());
        }
        break;

      case 'wa_remote_reply':
        final chat = (p['chatName'] as String?) ?? '';
        final txt = (p['text'] as String?) ?? '';
        if (androidBridge.isSupported && chat.isNotEmpty && txt.isNotEmpty) {
          unawaited(androidBridge.replyWhatsAppChat(chat, txt));
        }
        break;
    }
  }

  // ---------- Auto-Cycle Breaks & Spotify Integration ----------
  SpotifyPlaylistItem? get selectedSpotifyPlaylist {
    if (selectedSpotifyId == null) return null;
    for (final pl in spotifyPlaylists) {
      if (pl.id == selectedSpotifyId) return pl;
    }
    return null;
  }

  Future<void> setAutoStartBreak(bool enabled) async {
    autoStartBreak = enabled;
    notifyListeners();
    unawaited(db.setSetting('auto_start_break', enabled ? '1' : '0'));
  }

  Future<void> setAutoStartNextFocus(bool enabled) async {
    autoStartNextFocus = enabled;
    notifyListeners();
    unawaited(db.setSetting('auto_start_next_focus', enabled ? '1' : '0'));
  }

  Future<void> setAutoSpotifyOnFocus(bool enabled) async {
    autoSpotifyOnFocus = enabled;
    notifyListeners();
    unawaited(db.setSetting('auto_spotify_on_focus', enabled ? '1' : '0'));
  }

  Future<void> selectSpotifyPlaylist(String? id) async {
    selectedSpotifyId = id;
    notifyListeners();
    if (id != null) unawaited(db.setSetting('selected_spotify_id', id));
  }

  Future<void> addSpotifyPlaylist(String title, String uriOrUrl) async {
    final t = title.trim();
    final u = uriOrUrl.trim();
    if (t.isEmpty || u.isEmpty) return;
    final item = SpotifyPlaylistItem(id: _genId('spt'), title: t, uriOrUrl: u);
    spotifyPlaylists = [...spotifyPlaylists, item];
    selectedSpotifyId = item.id;
    notifyListeners();
    unawaited(db.upsertSpotifyPlaylist(item));
    unawaited(db.setSetting('selected_spotify_id', item.id));
  }

  Future<void> deleteSpotifyPlaylist(String id) async {
    spotifyPlaylists = spotifyPlaylists.where((p) => p.id != id).toList();
    if (selectedSpotifyId == id) {
      selectedSpotifyId = spotifyPlaylists.isNotEmpty ? spotifyPlaylists.first.id : null;
    }
    notifyListeners();
    unawaited(db.deleteSpotifyPlaylist(id));
  }

  Future<void> launchSelectedSpotify() async {
    final pl = selectedSpotifyPlaylist;
    if (pl == null) return;
    await mediaControl.openSpotifyUri(pl.uriOrUrl);
  }

  // ---------- Samsung Notes Bridge & Live S-Pen Study Canvas ----------
  StudyNoteItem? get activeStudyNote {
    if (activeStudyNoteId == null) return null;
    for (final n in studyNotes) {
      if (n.id == activeStudyNoteId) return n;
    }
    return null;
  }

  void setActiveStudyNote(String id) {
    activeStudyNoteId = id;
    notifyListeners();
  }

  Future<StudyNoteItem> createStudyNote({
    required String title,
    String tag = '#CSE',
    String source = 'live_canvas',
    String markdownBody = '',
    String attachmentName = '',
    String attachmentPath = '',
    String attachmentMime = '',
    bool broadcast = true,
  }) async {
    final note = StudyNoteItem(
      id: _genId('not'),
      title: title.trim().isEmpty ? 'Untitled Note' : title.trim(),
      tag: tag,
      source: source,
      markdownBody: markdownBody,
      attachmentName: attachmentName,
      attachmentPath: attachmentPath,
      attachmentMime: attachmentMime,
      updatedAt: DateTime.now(),
    );
    studyNotes = [note, ...studyNotes];
    activeStudyNoteId = note.id;
    notifyListeners();
    unawaited(db.upsertStudyNote(note));
    if (broadcast) unawaited(_broadcastStudyNote(note));
    return note;
  }

  Future<void> updateNoteMarkdown(String noteId, String md) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return;
    final updated = studyNotes[idx].copyWith(markdownBody: md, updatedAt: DateTime.now());
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    unawaited(db.upsertStudyNote(updated));
    unawaited(_broadcastStudyNote(updated));
  }

  Future<void> appendStrokeToNote(
    String noteId,
    CanvasStroke stroke, {
    bool broadcast = true,
  }) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return;
    final updated = studyNotes[idx].copyWith(
      strokes: [...studyNotes[idx].strokes, stroke],
      updatedAt: DateTime.now(),
    );
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    notifyListeners();
    unawaited(db.upsertStudyNote(updated));
    if (broadcast) {
      unawaited(_broadcast('canvas_stroke', {
        'noteId': noteId,
        'stroke': stroke.toJson(),
      }));
    }
  }

  Future<void> undoStrokeOnNote(String noteId) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0 || studyNotes[idx].strokes.isEmpty) return;
    final list = [...studyNotes[idx].strokes]..removeLast();
    final updated = studyNotes[idx].copyWith(strokes: list, updatedAt: DateTime.now());
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    notifyListeners();
    unawaited(db.upsertStudyNote(updated));
    unawaited(_broadcastStudyNote(updated));
  }

  Future<void> clearNoteCanvas(String noteId) async {
    final idx = studyNotes.indexWhere((n) => n.id == noteId);
    if (idx < 0) return;
    final updated = studyNotes[idx].copyWith(strokes: const [], updatedAt: DateTime.now());
    final copy = [...studyNotes];
    copy[idx] = updated;
    studyNotes = copy;
    notifyListeners();
    unawaited(db.upsertStudyNote(updated));
    unawaited(_broadcastStudyNote(updated));
  }

  Future<void> deleteStudyNote(String id, {bool broadcast = true}) async {
    studyNotes = studyNotes.where((n) => n.id != id).toList();
    if (activeStudyNoteId == id) {
      activeStudyNoteId = studyNotes.isNotEmpty ? studyNotes.first.id : null;
    }
    notifyListeners();
    unawaited(db.deleteStudyNote(id));
    if (broadcast) unawaited(_broadcast('study_note_delete', {'id': id}));
  }

  Future<void> importLocalNoteFile(String sourcePath, {String source = 'samsung_notes'}) async {
    final file = File(sourcePath);
    if (!file.existsSync()) return;
    final fileName = p.basename(sourcePath);
    final ext = p.extension(sourcePath).toLowerCase();
    final mime = ext == '.pdf'
        ? 'application/pdf'
        : (ext == '.png' ? 'image/png' : (ext == '.jpg' || ext == '.jpeg' ? 'image/jpeg' : 'text/plain'));

    final appDir = await getApplicationSupportDirectory();
    final notesDir = Directory(p.join(appDir.path, 'synced_notes'));
    await notesDir.create(recursive: true);
    final destPath = p.join(notesDir.path, '${DateTime.now().millisecondsSinceEpoch}_$fileName');
    await file.copy(destPath);

    String md = '';
    if (mime == 'text/plain') {
      try {
        md = await file.readAsString();
      } catch (_) {}
    }

    await createStudyNote(
      title: p.basenameWithoutExtension(fileName),
      source: source,
      markdownBody: md,
      attachmentName: fileName,
      attachmentPath: destPath,
      attachmentMime: mime,
    );
  }

  Future<void> setSamsungNotesWatchFolder(String folderPath) async {
    samsungNotesWatchFolder = folderPath.trim();
    notifyListeners();
    await db.setSetting('samsung_watch_folder', samsungNotesWatchFolder);
    _startSamsungFolderWatcher();
    await scanSamsungNotesWatchFolder();
  }

  void _startSamsungFolderWatcher() {
    _folderWatchTimer?.cancel();
    if (samsungNotesWatchFolder.isEmpty) return;
    _folderWatchTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => scanSamsungNotesWatchFolder(),
    );
  }

  Future<void> scanSamsungNotesWatchFolder() async {
    if (samsungNotesWatchFolder.isEmpty) return;
    final dir = Directory(samsungNotesWatchFolder);
    if (!dir.existsSync()) return;
    try {
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final ext = p.extension(entity.path).toLowerCase();
        if (!['.pdf', '.png', '.jpg', '.jpeg', '.txt', '.md'].contains(ext)) continue;
        final stat = entity.statSync();
        final stamp = '${entity.path}:${stat.modified.millisecondsSinceEpoch}:${stat.size}';
        if (_syncedWatchFileStamps.contains(stamp)) continue;
        _syncedWatchFileStamps.add(stamp);
        await importLocalNoteFile(entity.path, source: 'samsung_notes');
      }
    } catch (_) {}
  }

  Future<void> _drainPendingSharedNotes() async {
    final pending = await androidBridge.drainPendingSharedNotes();
    for (final m in pending) {
      await _onAndroidSharedNote(m);
    }
  }

  Future<void> _onAndroidSharedNote(Map<String, dynamic> m) async {
    final path = (m['filePath'] as String?) ?? '';
    final text = (m['text'] as String?) ?? '';
    final title = (m['title'] as String?) ?? 'Samsung Note';
    if (path.isNotEmpty && File(path).existsSync()) {
      await importLocalNoteFile(path, source: 'samsung_notes');
      showBanner(isArabic ? 'وصلت ملاحظة جديدة من Samsung Notes وتمت مزامنتها!' : 'Samsung Note imported & synced!');
    } else if (text.isNotEmpty) {
      await createStudyNote(title: title, source: 'samsung_notes', markdownBody: text);
      showBanner(isArabic ? 'تم حفظ نص Samsung Notes ومزامنته مع اللابتوب!' : 'Samsung Note text saved & synced!');
    }
  }

  Future<void> _broadcastStudyNote(StudyNoteItem note) async {
    final payload = Map<String, dynamic>.from(note.toMap());
    if (note.attachmentPath.isNotEmpty && File(note.attachmentPath).existsSync()) {
      final f = File(note.attachmentPath);
      if (f.lengthSync() <= 8 * 1024 * 1024) {
        payload['attachment_base64'] = base64Encode(await f.readAsBytes());
      }
    }
    await _broadcast('study_note_upsert', payload);
  }

  Future<void> _receiveSyncedStudyNote(Map<String, dynamic> payload) async {
    var note = StudyNoteItem.fromMap(payload);
    final b64 = payload['attachment_base64'] as String?;
    if (b64 != null && b64.isNotEmpty && note.attachmentName.isNotEmpty) {
      final appDir = await getApplicationSupportDirectory();
      final notesDir = Directory(p.join(appDir.path, 'synced_notes'));
      await notesDir.create(recursive: true);
      final dest = p.join(notesDir.path, '${note.id}_${note.attachmentName}');
      await File(dest).writeAsBytes(base64Decode(b64), flush: true);
      note = note.copyWith(attachmentPath: dest);
    }
    studyNotes = [note, ...studyNotes.where((n) => n.id != note.id)];
    activeStudyNoteId ??= note.id;
    notifyListeners();
    unawaited(db.upsertStudyNote(note));
  }

  // ---------- Real Engineering Analytics ----------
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

  /// Real Peak-Hours Analytics grouping completed deep-work minutes by time of day.
  Map<String, int> get focusMinutesByPeriod {
    final map = <String, int>{
      'morning': 0,   // 06:00 - 11:59
      'afternoon': 0, // 12:00 - 17:59
      'evening': 0,   // 18:00 - 23:59
      'night': 0,     // 00:00 - 05:59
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
