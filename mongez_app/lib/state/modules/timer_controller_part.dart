part of '../app_controller.dart';

/// Timer, Wall-Clock Deadline (v4.2), Alarms, Live Drop & Widget Synchronization Module.
extension TimerControllerModule on AppController {
  Future<void> selectProfile(String profileId, {bool broadcast = true}) async {
    HapticFeedback.selectionClick();
    activeProfileId = profileId;
    final p = activeProfile;
    focusPhase = FocusPhase.focus;
    totalSeconds = p.focusMinutes * 60;
    secondsLeft = totalSeconds;
    overtimeSeconds = 0;
    isTimerRunning = false;
    _sessionEndEpochMs = null;
    _tickTimer?.cancel();
    dndDuringFocus = p.enableDnd;
    antiPickupDuringFocus = p.enablePickupShield;
    _syncTimerNotifier();
    _notify();
    unawaited(_persistActiveTimerState());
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

  Future<void> _persistActiveTimerState() async {
    try {
      await db.setSetting('active_session_running', isTimerRunning ? '1' : '0');
      await db.setSetting('active_session_end_ms', _sessionEndEpochMs?.toString() ?? '');
      await db.setSetting('active_session_phase', focusPhase.name);
      await db.setSetting('active_session_total_s', totalSeconds.toString());
    } catch (e) {
      MongezLogger.warn('Timer', 'Failed to persist wall-clock state: $e');
    }
  }

  Future<void> _restoreWallClockSessionIfActive(Map<String, String> settings) async {
    final wasRunning = settings['active_session_running'] == '1';
    final endMs = int.tryParse(settings['active_session_end_ms'] ?? '');
    final savedPhase = settings['active_session_phase'];
    final savedTotal = int.tryParse(settings['active_session_total_s'] ?? '');
    if (!wasRunning || endMs == null) return;

    focusPhase = FocusPhase.values.firstWhere(
      (e) => e.name == savedPhase,
      orElse: () => FocusPhase.focus,
    );
    if (savedTotal != null && savedTotal > 0) {
      totalSeconds = savedTotal;
    }
    _sessionEndEpochMs = endMs;
    _sessionStartedAt = DateTime.fromMillisecondsSinceEpoch(endMs - totalSeconds * 1000);
    isTimerRunning = true;
    await reconcileTimerOnResume();
    if (isTimerRunning) {
      _startTicker();
    }
  }

  /// Wall-Clock Reconciliation (v4.2): zero timer drift after Doze / Sleep / Lock!
  Future<void> reconcileTimerOnResume({
    DateTime? nowOverride,
    bool syncNativeNow = true,
  }) async {
    if (!isTimerRunning || _sessionEndEpochMs == null) return;
    final now = nowOverride ?? DateTime.now();
    final res = WallClockTimerMath.reconcile(
      now: now,
      sessionEndEpochMs: _sessionEndEpochMs!,
      isFocusPhase: focusPhase == FocusPhase.focus,
      flowOvertimeEnabled: flowOvertimeEnabled,
    );

    if (res.shouldComplete) {
      secondsLeft = 0;
      overtimeSeconds = 0;
      await endFocusSession(completed: true);
      return;
    }

    final enteredOvertime = overtimeSeconds == 0 && res.overtimeSeconds > 0;
    secondsLeft = res.secondsLeft;
    overtimeSeconds = res.overtimeSeconds;
    _syncTimerNotifier();

    if (enteredOvertime) {
      unawaited(soundService.playCompletionChime());
      showBanner(isArabic
          ? 'دخلت وضع الانغماس (Flow Overtime) ✨ كمّل براحتك!'
          : 'Flow State Overtime active ✨ Extra deep work is being logged!');
    }
    if (androidBridge.isSupported && nowOverride == null) {
      if (syncNativeNow) {
        unawaited(_pushForegroundNotification(active: true));
        unawaited(_pushLiveDropOverlay(active: true));
        unawaited(_syncHomeWidgets());
      } else {
        if (secondsLeft > 0 && secondsLeft % 30 == 0) {
          unawaited(_pushForegroundNotification(active: true));
        }
        if (secondsLeft > 0 && secondsLeft % 60 == 0) {
          unawaited(_syncHomeWidgets());
        }
      }
    }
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
        ? (_sessionEndEpochMs ?? (DateTime.now().millisecondsSinceEpoch + (secondsLeft * 1000)))
        : 0;
    final elapsedSeconds = (totalSeconds - secondsLeft).clamp(0, totalSeconds);
    final phaseTitle = focusPhase == FocusPhase.focus ? s.deepFocusLabel : s.breakLabel;
    await androidBridge.updateForegroundFocusNotification(
      active: true,
      title: '${s.appName} · $phaseTitle',
      subtitle: '${AppController.formatTime(secondsLeft)} · ${activeTask?.title ?? s.appTagline}',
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
        ? (_sessionEndEpochMs ?? (DateTime.now().millisecondsSinceEpoch + (secondsLeft * 1000)))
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
    final nextExam = nextUpcomingExam;
    await androidBridge.updateHomeWidgets(
      timerText: overtimeSeconds > 0
          ? '+${AppController.formatTime(overtimeSeconds)}'
          : AppController.formatTime(secondsLeft),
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
      nextExamTitle: nextExam != null ? '${nextExam.courseTag} · ${nextExam.title}' : '',
      nextExamDays: nextExam?.daysRemaining ?? -1,
      nextExamDone: nextExam?.completedChapters ?? 0,
      nextExamTotal: nextExam?.totalChapters ?? 0,
      rainActive: soundService.current != FocusSoundscape.off,
      dndActive: remotePhoneDnd,
      langCode: langCode,
      endEpochMs: _sessionEndEpochMs ?? 0,
      overtimeSeconds: overtimeSeconds,
    );
  }

  Future<void> startOrResumeFocus({bool broadcast = true, DateTime? nowOverride}) async {
    if (isTimerRunning) return;
    HapticFeedback.mediumImpact();
    if (isAlarmRinging) await stopAlarm();

    final now = nowOverride ?? DateTime.now();
    isTimerRunning = true;
    _sessionStartedAt ??= now;
    _sessionEndEpochMs = now.millisecondsSinceEpoch + (secondsLeft * 1000) - (overtimeSeconds * 1000);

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

    unawaited(_persistActiveTimerState());
    if (androidBridge.isSupported) {
      unawaited(_pushForegroundNotification(active: true));
      unawaited(_pushLiveDropOverlay(active: true));
      unawaited(_syncHomeWidgets());
    }

    _syncTimerNotifier();
    _startTicker();
    if (broadcast) _broadcastTimerState();
    _notify();
  }

  Future<void> pauseFocus({bool broadcast = true, DateTime? nowOverride}) async {
    if (!isTimerRunning) return;
    HapticFeedback.lightImpact();
    if (_sessionEndEpochMs != null) {
      final res = WallClockTimerMath.reconcile(
        now: nowOverride ?? DateTime.now(),
        sessionEndEpochMs: _sessionEndEpochMs!,
        isFocusPhase: focusPhase == FocusPhase.focus,
        flowOvertimeEnabled: flowOvertimeEnabled,
      );
      secondsLeft = res.secondsLeft;
      overtimeSeconds = res.overtimeSeconds;
    }
    isTimerRunning = false;
    _sessionEndEpochMs = null;
    _tickTimer?.cancel();
    _syncTimerNotifier();
    unawaited(_persistActiveTimerState());
    if (androidBridge.isSupported) {
      unawaited(_pushRulesToAndroidNative());
      unawaited(_pushForegroundNotification(active: true));
      unawaited(_pushLiveDropOverlay(active: true));
      unawaited(_syncHomeWidgets());
    }
    if (broadcast) _broadcastTimerState();
    _notify();
  }

  Future<void> extendFiveMinutes({bool broadcast = true}) async {
    HapticFeedback.selectionClick();
    secondsLeft += 5 * 60;
    totalSeconds += 5 * 60;
    if (isTimerRunning && _sessionEndEpochMs != null) {
      _sessionEndEpochMs = _sessionEndEpochMs! + (5 * 60 * 1000);
      unawaited(_persistActiveTimerState());
    }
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

  /// Reduces remaining focus time by 5 minutes, clamped safely >= 60s (Mitigation D12).
  Future<void> reduceFiveMinutes({bool broadcast = true}) async {
    HapticFeedback.selectionClick();
    final nextSecs = (secondsLeft - 5 * 60).clamp(60, totalSeconds);
    final delta = secondsLeft - nextSecs;
    if (delta <= 0) return;
    secondsLeft = nextSecs;
    if (isTimerRunning && _sessionEndEpochMs != null) {
      _sessionEndEpochMs = _sessionEndEpochMs! - (delta * 1000);
      unawaited(_persistActiveTimerState());
    }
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

  Future<void> resetCurrentTimer({bool broadcast = true}) async {
    HapticFeedback.lightImpact();
    await stopAlarm();
    _tickTimer?.cancel();
    isTimerRunning = false;
    overtimeSeconds = 0;
    _sessionEndEpochMs = null;
    totalSeconds = (focusPhase == FocusPhase.focus
            ? activeProfile.focusMinutes
            : (focusPhase == FocusPhase.longBreak
                ? activeProfile.longBreakMinutes
                : activeProfile.shortBreakMinutes)) *
        60;
    secondsLeft = totalSeconds;
    _syncTimerNotifier();
    unawaited(_persistActiveTimerState());
    if (androidBridge.isSupported) {
      unawaited(_pushForegroundNotification(active: false));
      unawaited(_pushLiveDropOverlay(active: false));
      unawaited(_syncHomeWidgets());
    }
    if (broadcast) _broadcastTimerState();
    _notify();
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
    _sessionEndEpochMs = null;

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
      lastCompletedMinutes = (elapsed / 60).round().clamp(1, 240);
      completionBurstCounter++;
      final isLong = completedCycles % activeProfile.cyclesBeforeLongBreak == 0;
      focusPhase = isLong ? FocusPhase.longBreak : FocusPhase.shortBreak;
      totalSeconds =
          (isLong ? activeProfile.longBreakMinutes : activeProfile.shortBreakMinutes) * 60;
      secondsLeft = totalSeconds;
      if (autoSpotifyOnFocus) {
        unawaited(mediaControl.sendMediaPlayPause(forcePlay: false));
      }
      if (alarmEnabled) {
        await triggerAlarm(
          headline: s.alarmFocusDoneTitle,
          detail: s.alarmFocusDoneBody,
        );
      } else {
        unawaited(soundService.playCompletionChime());
      }
      showBanner(s.focusBreak);

      if (autoStartBreak) {
        isTimerRunning = true;
        _sessionEndEpochMs = DateTime.now().millisecondsSinceEpoch + (secondsLeft * 1000);
        _startTicker();
      }
    } else if (completed && !wasFocus) {
      focusPhase = FocusPhase.focus;
      totalSeconds = activeProfile.focusMinutes * 60;
      secondsLeft = totalSeconds;
      // Fix Alarm-After-Break Race (Bug B1 & Mitigation D8):
      // Stop any lingering ringtone first, then play a clean gentle chime by default
      // (or full alarm ONLY if breakAlarmGentleChime == false & autoStartNextFocus == false).
      await stopAlarm();
      if (alarmEnabled && !breakAlarmGentleChime && !autoStartNextFocus) {
        await triggerAlarm(
          headline: s.alarmBreakDoneTitle,
          detail: s.alarmBreakDoneBody,
        );
      } else {
        unawaited(soundService.playCompletionChime());
        showBanner(s.alarmBreakDoneTitle);
      }
      if (autoStartNextFocus) {
        _syncTimerNotifier();
        unawaited(_persistActiveTimerState());
        if (broadcast) _broadcastTimerState();
        _notify();
        await startOrResumeFocus(broadcast: broadcast);
        return;
      }
    } else {
      await stopAlarm();
      focusPhase = FocusPhase.focus;
      totalSeconds = activeProfile.focusMinutes * 60;
      secondsLeft = totalSeconds;
    }

    unawaited(_persistActiveTimerState());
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
    _notify();
  }

  void _startTicker() {
    _tickTimer?.cancel();
    _tickTimer = Timer.periodic(const Duration(seconds: 1), (_) async {
      if (!isTimerRunning) return;
      _sessionEndEpochMs ??= DateTime.now().millisecondsSinceEpoch + (secondsLeft * 1000);
      await reconcileTimerOnResume(syncNativeNow: false);
    });
  }

  // ---------- Real Pomodoro Alarm System ----------
  Future<void> setAlarmEnabled(bool v) async {
    alarmEnabled = v;
    _notify();
    unawaited(db.setSetting('alarm_enabled', v ? '1' : '0'));
  }

  Future<void> setBreakAlarmGentleChime(bool v) async {
    breakAlarmGentleChime = v;
    _notify();
    unawaited(db.setSetting('break_alarm_gentle', v ? '1' : '0'));
  }

  Future<void> setAlarmVibrate(bool v) async {
    alarmVibrate = v;
    _notify();
    unawaited(db.setSetting('alarm_vibrate', v ? '1' : '0'));
  }

  Future<void> setAlarmTone(AlarmTone tone) async {
    alarmTone = tone;
    _notify();
    unawaited(db.setSetting('alarm_tone', tone.name));
  }

  int _alarmIntId(String id) => id.hashCode & 0x7FFFFFFF;

  Future<void> addStudyAlarm(int hour, int minute, String label) async {
    final item = StudyAlarmItem(
      id: _genId('alm'),
      hour: hour,
      minute: minute,
      label: label.trim().isEmpty
          ? (isArabic ? 'وقت المذاكرة' : 'Study Session')
          : label.trim(),
    );
    studyAlarms = [...studyAlarms, item];
    _notify();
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
    _notify();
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
    _notify();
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
            detail: isArabic
                ? 'ميعاد جلستك اليومية — يلا نبدأ ننجز!'
                : 'Scheduled study alarm — time to lock in!',
          );
          break;
        }
      }
    });
  }

  Future<void> testAlarm() async {
    await triggerAlarm(
      headline: s.alarmTitle,
      detail: isArabic
          ? 'تجربة صوت واهتزاز منبّه مُنجِز'
          : 'Testing Mongez alarm tone & vibration',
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
    _notify();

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
    _notify();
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
    _notify();
    unawaited(db.setSetting('auto_start_break', enabled ? '1' : '0'));
  }

  Future<void> setAutoStartNextFocus(bool enabled) async {
    autoStartNextFocus = enabled;
    _notify();
    unawaited(db.setSetting('auto_start_next_focus', enabled ? '1' : '0'));
  }

  Future<void> setAutoSpotifyOnFocus(bool enabled) async {
    autoSpotifyOnFocus = enabled;
    _notify();
    unawaited(db.setSetting('auto_spotify_on_focus', enabled ? '1' : '0'));
  }

  Future<void> selectSpotifyPlaylist(String? id) async {
    selectedSpotifyId = id;
    _notify();
    if (id != null) unawaited(db.setSetting('selected_spotify_id', id));
  }

  Future<void> addSpotifyPlaylist(String title, String uriOrUrl) async {
    final t = title.trim();
    final u = uriOrUrl.trim();
    if (t.isEmpty || u.isEmpty) return;
    final item = SpotifyPlaylistItem(id: _genId('spt'), title: t, uriOrUrl: u);
    spotifyPlaylists = [...spotifyPlaylists, item];
    selectedSpotifyId = item.id;
    _notify();
    unawaited(db.upsertSpotifyPlaylist(item));
    unawaited(db.setSetting('selected_spotify_id', item.id));
  }

  Future<void> deleteSpotifyPlaylist(String id) async {
    spotifyPlaylists = spotifyPlaylists.where((p) => p.id != id).toList();
    if (selectedSpotifyId == id) {
      selectedSpotifyId = spotifyPlaylists.isNotEmpty ? spotifyPlaylists.first.id : null;
    }
    _notify();
    unawaited(db.deleteSpotifyPlaylist(id));
  }

  Future<void> launchSelectedSpotify() async {
    final pl = selectedSpotifyPlaylist;
    if (pl == null) return;
    await mediaControl.openSpotifyUri(pl.uriOrUrl);
  }
}
