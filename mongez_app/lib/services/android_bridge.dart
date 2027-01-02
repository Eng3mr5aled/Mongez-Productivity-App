import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/services.dart';
import '../core/utils/mongez_logger.dart';
import '../data/models/models.dart';

/// Native Android bridge connecting Flutter to:
/// - MongezNotificationListenerService (per-app mute, quarantine & VIP WhatsApp reader/reply)
/// - MongezFocusForegroundService (Samsung Live Upper Chronometer + 800ms Social App Lock)
/// - MongezPomodoroWidgetProvider & MongezTasksWidgetProvider (Home Screen Widgets)
/// - MongezAlarmReceiver (AlarmManager scheduled daily study alarms)
class AndroidBridge {
  static const _method = MethodChannel('com.mongez.app/native');
  static const _events = EventChannel('com.mongez.app/events');

  final _quarantineController = StreamController<QuarantinedNotification>.broadcast();
  final _blockedAppOpenedController = StreamController<String>.broadcast();
  final _sharedNoteController = StreamController<Map<String, dynamic>>.broadcast();
  final _waVipMessageController = StreamController<WhatsAppVipMessage>.broadcast();
  final _openVaultController = StreamController<String>.broadcast();
  final _notifTimerActionController = StreamController<String>.broadcast();
  StreamSubscription<dynamic>? _eventSub;

  Stream<QuarantinedNotification> get onNotificationQuarantined => _quarantineController.stream;
  Stream<String> get onBlockedAppOpened => _blockedAppOpenedController.stream;
  Stream<Map<String, dynamic>> get onSharedNoteReceived => _sharedNoteController.stream;
  Stream<WhatsAppVipMessage> get onWaVipMessage => _waVipMessageController.stream;
  Stream<String> get onOpenDeepFocusVault => _openVaultController.stream;
  Stream<String> get onNotifTimerAction => _notifTimerActionController.stream;

  bool get isSupported => Platform.isAndroid;

  void startListening() {
    if (!isSupported) return;
    _eventSub?.cancel();
    _eventSub = _events.receiveBroadcastStream().listen(
      (event) {
        if (event is! Map) return;
        final type = event['type'] as String?;
        switch (type) {
          case 'quarantined':
            _quarantineController.add(
              QuarantinedNotification(
                id: (event['id'] as String?) ?? 'q_${DateTime.now().microsecondsSinceEpoch}',
                packageName: (event['packageName'] as String?) ?? '',
                appLabel: (event['appLabel'] as String?) ?? '',
                sender: (event['sender'] as String?) ?? '',
                bodyPreview: (event['bodyPreview'] as String?) ?? '',
                receivedAt: DateTime.fromMillisecondsSinceEpoch(
                  (event['receivedAt'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
                ),
              ),
            );
            break;
          case 'blocked_app_opened':
            final appLabel = (event['appLabel'] as String?) ?? '';
            if (appLabel.isNotEmpty) _blockedAppOpenedController.add(appLabel);
            break;
          case 'open_deep_focus_vault':
            _openVaultController.add((event['appLabel'] as String?) ?? '');
            break;
          case 'shared_note':
            _sharedNoteController.add(Map<String, dynamic>.from(event));
            break;
          case 'wa_vip_message':
            _waVipMessageController.add(WhatsAppVipMessage.fromMap(Map<String, dynamic>.from(event)));
            break;
          case 'notif_timer_action':
            final action = (event['action'] as String?) ?? '';
            if (action.isNotEmpty) _notifTimerActionController.add(action);
            break;
        }
      },
      onError: (_) {},
    );
  }

  Future<AndroidPermissionState> getDeviceStatus() async {
    if (!isSupported) return const AndroidPermissionState();
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getDeviceStatus');
      if (res == null) return const AndroidPermissionState();
      return AndroidPermissionState.fromMap(res);
    } catch (_) {
      return const AndroidPermissionState();
    }
  }

  Future<List<ManagedApp>> getInstalledApps() async {
    if (!isSupported) return const [];
    try {
      final res = await _method.invokeMethod<List<dynamic>>('getInstalledApps');
      if (res == null) return const [];
      return res.whereType<Map<dynamic, dynamic>>().map((m) {
        return ManagedApp(
          packageName: (m['packageName'] as String?) ?? '',
          appLabel: (m['appLabel'] as String?) ?? '',
          category: (m['category'] as String?) ?? 'Other',
        );
      }).where((a) => a.packageName.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Retrieves or creates a 256-bit master DEK protected by Android Keystore.
  Future<Uint8List?> getOrCreateMasterKey() async {
    if (!isSupported) return null;
    try {
      final b64 = await _method.invokeMethod<String>('getOrCreateMasterKey');
      if (b64 == null || b64.isEmpty) return null;
      return Uint8List.fromList(base64Url.decode(b64));
    } catch (e) {
      MongezLogger.warn('AndroidBridge', 'getOrCreateMasterKey failed: $e');
      return null;
    }
  }

  Future<void> syncShieldRules({
    required List<String> mutedPackages,
    required List<String> vipKeywords,
    required List<String> waVipChats,
    List<String> waUpperPassThroughChats = const [],
    required bool focusActive,
    required bool antiPickupEnabled,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('setShieldRules', {
        'mutedPackages': mutedPackages,
        'vipKeywords': vipKeywords,
        'waVipChats': waVipChats,
        'waUpperPassThroughChats': waUpperPassThroughChats,
        'focusActive': focusActive,
        'antiPickupEnabled': antiPickupEnabled,
      });
    } catch (e) {
      MongezLogger.warn('AndroidBridge', 'syncShieldRules failed: $e');
    }
  }

  Future<bool> setDndEnabled(bool enabled) async {
    if (!isSupported) return false;
    try {
      final ok = await _method.invokeMethod<bool>('setDndEnabled', {'enabled': enabled});
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateForegroundFocusNotification({
    required bool active,
    required String title,
    required String subtitle,
    int endEpochMs = 0,
    int totalSeconds = 3000,
    int elapsedSeconds = 0,
    bool isRunning = true,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('updateForegroundService', {
        'active': active,
        'title': title,
        'subtitle': subtitle,
        'endEpochMs': endEpochMs,
        'totalSeconds': totalSeconds,
        'elapsedSeconds': elapsedSeconds,
        'isRunning': isRunning,
      });
    } catch (_) {}
  }

  Future<void> updateHomeWidgets({
    required String timerText,
    required String phaseLabel,
    required String activeTask,
    required List<String> tasks,
    required int doneCount,
    required int totalCount,
    bool isRunning = false,
    int progressPct = 0,
    int streakDays = 0,
    int deepMinutes = 0,
    int mutedCount = 0,
    String latestVip = '💬 واتساب VIP · جاهز لرسائلك المهمة',
    int weekMask = 0,
    String nextExamTitle = '',
    int nextExamDays = -1,
    int nextExamDone = 0,
    int nextExamTotal = 0,
    bool rainActive = false,
    bool dndActive = false,
    String langCode = 'ar',
    int endEpochMs = 0,
    int overtimeSeconds = 0,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('updateHomeWidgets', {
        'timerText': timerText,
        'phaseLabel': phaseLabel,
        'activeTask': activeTask,
        'tasks': tasks,
        'doneCount': doneCount,
        'totalCount': totalCount,
        'isRunning': isRunning,
        'progressPct': progressPct,
        'streakDays': streakDays,
        'deepMinutes': deepMinutes,
        'mutedCount': mutedCount,
        'latestVip': latestVip,
        'weekMask': weekMask,
        'nextExamTitle': nextExamTitle,
        'nextExamDays': nextExamDays,
        'nextExamDone': nextExamDone,
        'nextExamTotal': nextExamTotal,
        'rainActive': rainActive,
        'dndActive': dndActive,
        'langCode': langCode,
        'endEpochMs': endEpochMs,
        'overtimeSeconds': overtimeSeconds,
      });
    } catch (e) {
      MongezLogger.warn('AndroidBridge', 'updateHomeWidgets failed: $e');
    }
  }

  Future<void> updateLiveDrop({
    required bool active,
    required String style,
    required String title,
    required String task,
    int endEpochMs = 0,
    int secondsLeft = 3000,
    int totalSeconds = 3000,
    bool isRunning = true,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('updateLiveDrop', {
        'active': active,
        'style': style,
        'title': title,
        'task': task,
        'endEpochMs': endEpochMs,
        'secondsLeft': secondsLeft,
        'totalSeconds': totalSeconds,
        'isRunning': isRunning,
      });
    } catch (_) {}
  }

  Future<bool> replyWhatsAppChat(String chatName, String message) async {
    if (!isSupported) return false;
    try {
      final ok = await _method.invokeMethod<bool>('replyWhatsAppChat', {
        'chatName': chatName,
        'message': message,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Opens Android's native Contacts picker (zero runtime permissions required!)
  /// and returns the exact contact display name as shown in WhatsApp notifications.
  Future<String?> pickContactName() async {
    if (!isSupported) return null;
    try {
      final name = await _method.invokeMethod<String>('pickContact');
      return (name != null && name.trim().isNotEmpty) ? name.trim() : null;
    } catch (_) {
      return null;
    }
  }

  /// Returns recently detected WhatsApp individual & group chat titles from notifications.
  Future<List<String>> getRecentWaChats() async {
    if (!isSupported) return const [];
    try {
      final res = await _method.invokeMethod<List<dynamic>>('getRecentWaChats');
      if (res == null) return const [];
      return res.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<bool> openWhatsApp() async {
    if (!isSupported) return false;
    try {
      final ok = await _method.invokeMethod<bool>('openWhatsApp');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> scheduleDailyAlarm({
    required int id,
    required int hour,
    required int minute,
    required String label,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('scheduleDailyAlarm', {
        'id': id,
        'hour': hour,
        'minute': minute,
        'label': label,
      });
    } catch (_) {}
  }

  Future<void> cancelDailyAlarm(int id) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('cancelDailyAlarm', {'id': id});
    } catch (_) {}
  }

  Future<List<QuarantinedNotification>> drainPendingQuarantined() async {
    if (!isSupported) return const [];
    try {
      final res = await _method.invokeMethod<List<dynamic>>('drainPendingQuarantined');
      if (res == null) return const [];
      return res.whereType<Map<dynamic, dynamic>>().map((e) {
        return QuarantinedNotification(
          id: (e['id'] as String?) ?? 'q_${DateTime.now().microsecondsSinceEpoch}',
          packageName: (e['packageName'] as String?) ?? '',
          appLabel: (e['appLabel'] as String?) ?? '',
          sender: (e['sender'] as String?) ?? '',
          bodyPreview: (e['bodyPreview'] as String?) ?? '',
          receivedAt: DateTime.fromMillisecondsSinceEpoch(
            (e['receivedAt'] as int?) ?? DateTime.now().millisecondsSinceEpoch,
          ),
        );
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  Future<List<WhatsAppVipMessage>> drainPendingWaMessages() async {
    if (!isSupported) return const [];
    try {
      final res = await _method.invokeMethod<List<dynamic>>('drainPendingWaMessages');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => WhatsAppVipMessage.fromMap(Map<String, dynamic>.from(e)))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> dispatchMediaControl(String action) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('dispatchMediaControl', {'action': action});
    } catch (_) {}
  }

  Future<void> triggerNativeAlarm({
    required bool useSystemRingtone,
    required bool vibrate,
    required String title,
    required String body,
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('triggerNativeAlarm', {
        'useSystemRingtone': useSystemRingtone,
        'vibrate': vibrate,
        'title': title,
        'body': body,
      });
    } catch (_) {}
  }

  Future<void> stopNativeAlarm() async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('stopNativeAlarm');
    } catch (_) {}
  }

  Future<List<Map<String, dynamic>>> drainPendingSharedNotes() async {
    if (!isSupported) return const [];
    try {
      final res = await _method.invokeMethod<List<dynamic>>('drainPendingSharedNotes');
      if (res == null) return const [];
      return res
          .whereType<Map<dynamic, dynamic>>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> openPermissionSettings(String permissionType) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod('openPermissionSettings', {'type': permissionType});
    } catch (_) {}
  }

  Future<void> dispose() async {
    await _eventSub?.cancel();
    await _quarantineController.close();
    await _blockedAppOpenedController.close();
    await _sharedNoteController.close();
    await _waVipMessageController.close();
    await _openVaultController.close();
    await _notifTimerActionController.close();
  }
}
