part of '../app_controller.dart';

/// Android Native Shield, Social App Locker, Quarantine Box & VIP WhatsApp Module.
extension ShieldControllerModule on AppController {
  Future<void> refreshAndroidStatus() async {
    if (!androidBridge.isSupported) return;
    androidStatus = await androidBridge.getDeviceStatus();
    remotePhoneDnd = androidStatus.isDndActive;
    _notify();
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
    _notify();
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
    _notify();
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
    managedApps = copy;
    _notify();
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
    _notify();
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
    _notify();
    unawaited(db.upsertManagedApps(managedApps));
    unawaited(_pushRulesToAndroidNative());
    unawaited(_broadcast('installed_apps_sync', {
      'apps': managedApps.map((a) => a.toMap()).toList(),
    }));
  }

  Future<void> allowAllApps() async {
    HapticFeedback.lightImpact();
    managedApps = managedApps.map((a) => a.copyWith(isMuted: false)).toList();
    _notify();
    unawaited(db.upsertManagedApps(managedApps));
    unawaited(_pushRulesToAndroidNative());
    unawaited(_broadcast('installed_apps_sync', {
      'apps': managedApps.map((a) => a.toMap()).toList(),
    }));
  }

  Future<void> setVipKeywords(String keywords, {bool broadcast = true}) async {
    vipKeywords = keywords;
    _notify();
    unawaited(db.setSetting('vip_keywords', keywords));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('vip_keywords_sync', {'keywords': keywords}));
    }
  }

  Future<void> setDndDuringFocus(bool enabled) async {
    dndDuringFocus = enabled;
    _notify();
    unawaited(db.setSetting('dnd_during_focus', enabled ? '1' : '0'));
  }

  Future<void> setAntiPickupDuringFocus(bool enabled) async {
    antiPickupDuringFocus = enabled;
    _notify();
    unawaited(db.setSetting('anti_pickup_during_focus', enabled ? '1' : '0'));
    unawaited(_pushRulesToAndroidNative());
  }

  Future<void> togglePhoneDndNow({bool? forceValue, bool broadcast = true}) async {
    HapticFeedback.lightImpact();
    final next = forceValue ?? !remotePhoneDnd;
    remotePhoneDnd = next;
    _notify();
    if (androidBridge.isSupported) {
      await androidBridge.setDndEnabled(next);
      await refreshAndroidStatus();
      unawaited(_syncHomeWidgets());
    }
    if (broadcast) {
      unawaited(_broadcast('remote_dnd', {'enabled': next}));
    }
  }

  Future<void> markAllQuarantinedRead() async {
    quarantined = quarantined.map((q) => q.copyWith(isRead: true)).toList();
    _notify();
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
      waUpperPassThroughChats: waUpperPassThroughChats,
      focusActive: isTimerRunning && focusPhase == FocusPhase.focus,
      antiPickupEnabled: antiPickupDuringFocus,
    );
  }

  List<ManagedApp> get vipApps => managedApps.where((a) => a.isVip).toList();

  bool isWaUpperPassThrough(String chatName) {
    final norm = chatName.trim().toLowerCase();
    return waUpperPassThroughChats.any((c) => c.trim().toLowerCase() == norm);
  }

  Future<void> toggleWaUpperPassThrough(String chatName, {bool broadcast = true}) async {
    final trimmed = chatName.trim();
    if (trimmed.isEmpty) return;
    if (isWaUpperPassThrough(trimmed)) {
      waUpperPassThroughChats = waUpperPassThroughChats
          .where((c) => c.trim().toLowerCase() != trimmed.toLowerCase())
          .toList();
    } else {
      waUpperPassThroughChats = [...waUpperPassThroughChats, trimmed];
    }
    _notify();
    unawaited(db.setSetting('wa_upper_passthrough', waUpperPassThroughChats.join(', ')));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('wa_upper_passthrough_sync', {'chats': waUpperPassThroughChats}));
    }
  }

  // ---------- VIP WhatsApp Chats (Read & Reply Inside Mongez) ----------
  Future<void> refreshRecentWaChats() async {
    if (!androidBridge.isSupported) return;
    recentWaChats = await androidBridge.getRecentWaChats();
    _notify();
  }

  Future<String?> pickContactAndAddWaVip() async {
    final name = await androidBridge.pickContactName();
    if (name != null && name.isNotEmpty) {
      await addWaVipChat(name);
      showBanner(isArabic
          ? 'تم إضافة "$name" لمحادثات واتساب VIP ✓'
          : 'Added "$name" to WhatsApp VIP ✓');
    }
    return name;
  }

  Future<void> addWaVipChat(String name, {bool broadcast = true}) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    if (waVipChats.any((c) => c.toLowerCase() == trimmed.toLowerCase())) return;
    waVipChats = [...waVipChats, trimmed];
    _notify();
    unawaited(db.setSetting('wa_vip_chats', waVipChats.join(', ')));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('wa_vip_chats_sync', {'chats': waVipChats}));
    }
  }

  Future<void> removeWaVipChat(String name, {bool broadcast = true}) async {
    waVipChats = waVipChats.where((c) => c != name).toList();
    waUpperPassThroughChats = waUpperPassThroughChats
        .where((c) => c.trim().toLowerCase() != name.trim().toLowerCase())
        .toList();
    _notify();
    unawaited(db.setSetting('wa_vip_chats', waVipChats.join(', ')));
    unawaited(db.setSetting('wa_upper_passthrough', waUpperPassThroughChats.join(', ')));
    unawaited(_pushRulesToAndroidNative());
    if (broadcast) {
      unawaited(_broadcast('wa_vip_chats_sync', {'chats': waVipChats}));
      unawaited(_broadcast('wa_upper_passthrough_sync', {'chats': waUpperPassThroughChats}));
    }
  }

  Future<void> clearWaChat(String chatName) async {
    waMessages = waMessages.where((m) => m.chatName != chatName).toList();
    _notify();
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
    _notify();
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
    _notify();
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
    _notify();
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
      case 'reduce_5':
        unawaited(reduceFiveMinutes());
        break;
      case 'reset_timer':
        unawaited(resetCurrentTimer());
        break;
      case 'stop_alarm':
        unawaited(stopAlarm());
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
      case 'toggle_rain':
        final next = soundService.current == FocusSoundscape.softRain
            ? FocusSoundscape.off
            : FocusSoundscape.softRain;
        unawaited(soundService.setSoundscape(next).then((_) => _syncHomeWidgets()));
        break;
      case 'toggle_dnd':
        unawaited(togglePhoneDndNow());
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
    _notify();
    unawaited(db.insertQuarantined(item));
    unawaited(_broadcast('quarantine_event', item.toMap()));
  }

  void _onLocalBlockedAppOpened(String appLabel) {
    _sessionPickups++;
    pickupAlertAppName = appLabel;
    _notify();
  }
}
