import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/models.dart';
import '../../services/sound_service.dart';
import '../../state/app_controller.dart';

/// Clean, tactile Modal Bottom Sheets keeping the Focus home screen serene
/// while putting full Pomodoro Alarm, Rain/Spotify Audio, Parking Lot,
/// and Onboarding control 1 tap away.
class MongezSheets {
  static Future<void> showAlarmSheet(BuildContext context, AppController c) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.fc.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.fc.radius)),
      ),
      builder: (ctx) => _AlarmControlSheet(controller: c),
    );
  }

  static Future<void> showAudioSpotifySheet(BuildContext context, AppController c) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.fc.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.fc.radius)),
      ),
      builder: (ctx) => _AudioSpotifySheet(controller: c),
    );
  }

  static Future<void> showParkingLotSheet(BuildContext context, AppController c) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.fc.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.fc.radius)),
      ),
      builder: (ctx) => _ParkingLotSheet(controller: c),
    );
  }

  static Future<void> showOnboardingSheet(BuildContext context, AppController c) {
    return showModalBottomSheet<void>(
      context: context,
      isDismissible: false,
      enableDrag: false,
      isScrollControlled: true,
      backgroundColor: context.fc.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.fc.radius)),
      ),
      builder: (ctx) => _OnboardingSheet(controller: c),
    );
  }
}

class _SheetHandle extends StatelessWidget {
  const _SheetHandle();
  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 42,
        height: 4.5,
        margin: const EdgeInsets.only(bottom: 16),
        decoration: BoxDecoration(
          color: context.fc.borderHighlight,
          borderRadius: BorderRadius.circular(999),
        ),
      ),
    );
  }
}

class _AlarmControlSheet extends StatefulWidget {
  const _AlarmControlSheet({required this.controller});
  final AppController controller;

  @override
  State<_AlarmControlSheet> createState() => _AlarmControlSheetState();
}

class _AlarmControlSheetState extends State<_AlarmControlSheet> {
  Future<void> _pickNewDailyAlarm() async {
    final c = widget.controller;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
    );
    if (picked == null || !mounted) return;
    final labelCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.fc.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ctx.fc.radius),
          side: BorderSide(color: ctx.fc.border),
        ),
        title: Text(c.s.addStudyAlarmBtn, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        content: TextField(
          controller: labelCtrl,
          autofocus: true,
          decoration: InputDecoration(
            hintText: c.isArabic ? 'مثلاً: مذاكرة Algorithms' : 'e.g. Study Algorithms',
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(c.s.cancelBtn)),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: ctx.fc.accent, foregroundColor: ctx.fc.accentOnColor),
            onPressed: () {
              c.addStudyAlarm(picked.hour, picked.minute, labelCtrl.text);
              Navigator.pop(ctx);
            },
            child: Text(c.s.saveBtn),
          ),
        ],
      ),
    );
    labelCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollCtrl) => ListView(
            controller: scrollCtrl,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              const _SheetHandle(),
              Row(
                children: [
                  Icon(Icons.alarm_rounded, color: fc.accent, size: 22),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(c.s.alarmTitle, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: () => c.isAlarmRinging ? c.stopAlarm() : c.testAlarm(),
                    icon: Icon(c.isAlarmRinging ? Icons.stop_rounded : Icons.volume_up_rounded, size: 16),
                    label: Text(c.isAlarmRinging ? c.s.stopAlarmBtn : c.s.testAlarmBtn, style: const TextStyle(fontSize: 12)),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Main Alarm & Auto-Cycle Toggles
              Material(
                color: fc.surfaceSub,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(fc.radiusSm),
                  side: BorderSide(color: fc.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  children: [
                    SwitchListTile(
                      title: Text(c.s.alarmEnabledLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      value: c.alarmEnabled,
                      onChanged: c.setAlarmEnabled,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text(c.s.alarmVibrateLabel, style: const TextStyle(fontSize: 13)),
                      value: c.alarmVibrate,
                      onChanged: c.setAlarmVibrate,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text(c.s.autoStartBreakLabel, style: const TextStyle(fontSize: 13)),
                      value: c.autoStartBreak,
                      onChanged: c.setAutoStartBreak,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text(c.s.autoStartFocusLabel, style: const TextStyle(fontSize: 13)),
                      value: c.autoStartNextFocus,
                      onChanged: c.setAutoStartNextFocus,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      title: Text(c.s.flowOvertimeLabel, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                      value: c.flowOvertimeEnabled,
                      onChanged: c.setFlowOvertimeEnabled,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),
              Text(c.s.alarmToneLabel, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fc.textMuted)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final entry in [
                    (AlarmTone.zenBell, c.s.toneZenBell),
                    (AlarmTone.classicBell, c.s.toneClassic),
                    (AlarmTone.digitalPulse, c.s.toneDigital),
                    (AlarmTone.systemPhoneAlarm, c.s.toneSystem),
                  ])
                    ChoiceChip(
                      label: Text(
                        entry.$2,
                        style: TextStyle(
                          fontSize: 12,
                          color: c.alarmTone == entry.$1 ? fc.accent : fc.textPrimary,
                          fontWeight: c.alarmTone == entry.$1 ? FontWeight.w700 : FontWeight.w500,
                        ),
                      ),
                      checkmarkColor: fc.accent,
                      selected: c.alarmTone == entry.$1,
                      selectedColor: fc.accentSoft,
                      backgroundColor: fc.surfaceSub,
                      side: BorderSide(color: c.alarmTone == entry.$1 ? fc.accent : fc.borderHighlight),
                      onSelected: (_) => c.setAlarmTone(entry.$1),
                    ),
                ],
              ),

              const SizedBox(height: 14),
              Row(
                children: [
                  Icon(Icons.volume_down_rounded, size: 18, color: fc.textMuted),
                  Expanded(
                    child: Slider(
                      value: c.soundService.alarmVolume,
                      min: 0.1,
                      max: 1.0,
                      activeColor: fc.accent,
                      onChanged: (v) async {
                        await c.soundService.setAlarmVolume(v);
                        if (mounted) setState(() {});
                      },
                    ),
                  ),
                  Icon(Icons.volume_up_rounded, size: 18, color: fc.accent),
                ],
              ),

              const SizedBox(height: 16),
              const Divider(),
              const SizedBox(height: 14),

              // Daily Study Alarms Section
              Row(
                children: [
                  Icon(Icons.notifications_active_outlined, size: 18, color: fc.secondary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(c.s.studyAlarmsTitle, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                  ),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: fc.secondary,
                      foregroundColor: fc.accentOnColor,
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    onPressed: _pickNewDailyAlarm,
                    icon: const Icon(Icons.add_alarm_rounded, size: 16),
                    label: Text(c.s.addStudyAlarmBtn, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              if (c.studyAlarms.isEmpty)
                Text(
                  c.isArabic
                      ? 'ضيف منبّهات لمواعيد مذاكرتك اليومية (مثلاً 08:00 مساءً) عشان مُنجِز يفكرك تلقائياً.'
                      : 'Add daily study alarms so Mongez nudges you at your scheduled focus hours.',
                  style: TextStyle(fontSize: 12.5, color: fc.textMuted),
                )
              else
                for (final alm in c.studyAlarms)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: fc.surfaceSub,
                        borderRadius: BorderRadius.circular(fc.radiusSm),
                        border: Border.all(color: alm.enabled ? fc.secondary.withValues(alpha: 0.5) : fc.border),
                      ),
                      child: Row(
                        children: [
                          Directionality(
                            textDirection: TextDirection.ltr,
                            child: Text(
                              alm.formattedTime,
                              style: TextStyle(
                                fontFamily: 'MongezMono',
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: alm.enabled ? fc.accent : fc.textMuted,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(child: Text(alm.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600))),
                          Switch(value: alm.enabled, onChanged: (_) => c.toggleStudyAlarm(alm.id)),
                          IconButton(
                            iconSize: 18,
                            onPressed: () => c.deleteStudyAlarm(alm.id),
                            icon: Icon(Icons.delete_outline_rounded, color: fc.textMuted),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
          ),
        );
      },
    );
  }
}

class _AudioSpotifySheet extends StatefulWidget {
  const _AudioSpotifySheet({required this.controller});
  final AppController controller;

  @override
  State<_AudioSpotifySheet> createState() => _AudioSpotifySheetState();
}

class _AudioSpotifySheetState extends State<_AudioSpotifySheet> {
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 24),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                Row(
                  children: [
                    Icon(Icons.water_drop_rounded, color: fc.secondary, size: 22),
                    const SizedBox(width: 10),
                    Text(c.s.soundTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                  ],
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in [
                      (FocusSoundscape.off, c.s.soundOff, Icons.volume_off_rounded),
                      (FocusSoundscape.softRain, c.s.soundRain, Icons.water_drop_outlined),
                      (FocusSoundscape.brownNoise, c.s.soundBrown, Icons.waves_rounded),
                      (FocusSoundscape.deepDrone, c.s.soundDrone, Icons.graphic_eq_rounded),
                    ])
                      ChoiceChip(
                        avatar: Icon(
                          entry.$3,
                          size: 16,
                          color: c.soundService.current == entry.$1 ? fc.secondary : fc.textMuted,
                        ),
                        label: Text(
                          entry.$2,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: c.soundService.current == entry.$1 ? FontWeight.w700 : FontWeight.w500,
                            color: c.soundService.current == entry.$1 ? fc.secondary : fc.textPrimary,
                          ),
                        ),
                        checkmarkColor: fc.secondary,
                        selected: c.soundService.current == entry.$1,
                        selectedColor: fc.secondarySoft,
                        backgroundColor: fc.surfaceSub,
                        side: BorderSide(
                          color: c.soundService.current == entry.$1 ? fc.secondary : fc.borderHighlight,
                        ),
                        onSelected: (_) async {
                          await c.soundService.setSoundscape(entry.$1);
                          if (mounted) setState(() {});
                        },
                      ),
                  ],
                ),
                if (c.soundService.current != FocusSoundscape.off) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Icon(Icons.volume_down_rounded, size: 18, color: fc.textMuted),
                      Expanded(
                        child: Slider(
                          value: c.soundService.volume,
                          activeColor: fc.secondary,
                          onChanged: (v) async {
                            await c.soundService.setVolume(v);
                            if (mounted) setState(() {});
                          },
                        ),
                      ),
                      Icon(Icons.volume_up_rounded, size: 18, color: fc.secondary),
                    ],
                  ),
                ],

                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 14),

                Row(
                  children: [
                    Icon(Icons.library_music_rounded, color: fc.accent, size: 20),
                    const SizedBox(width: 8),
                    Text(c.s.spotifyTitle, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 10),

                if (c.spotifyPlaylists.isNotEmpty) ...[
                  Material(
                    color: fc.surfaceSub,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(fc.radiusSm),
                      side: BorderSide(color: fc.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final pl in c.spotifyPlaylists)
                          ListTile(
                            dense: true,
                            leading: Icon(
                              c.selectedSpotifyId == pl.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                              color: c.selectedSpotifyId == pl.id ? fc.secondary : fc.textMuted,
                            ),
                            title: Text(pl.title, style: const TextStyle(fontWeight: FontWeight.w600)),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: Icon(Icons.play_arrow_rounded, color: fc.secondary),
                                  onPressed: () {
                                    c.selectSpotifyPlaylist(pl.id);
                                    c.launchSelectedSpotify();
                                  },
                                ),
                                IconButton(
                                  icon: Icon(Icons.delete_outline_rounded, size: 18, color: fc.textMuted),
                                  onPressed: () => c.deleteSpotifyPlaylist(pl.id),
                                ),
                              ],
                            ),
                            onTap: () => c.selectSpotifyPlaylist(pl.id),
                          ),
                        const Divider(height: 1),
                        SwitchListTile(
                          dense: true,
                          title: Text(c.s.spotifyAutoLabel, style: const TextStyle(fontSize: 12.5)),
                          value: c.autoSpotifyOnFocus,
                          onChanged: c.setAutoSpotifyOnFocus,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.tonalIcon(
                          onPressed: () => c.launchSelectedSpotify(),
                          icon: const Icon(Icons.open_in_new_rounded, size: 16),
                          label: Text(c.s.playNow),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => c.mediaControl.sendMediaPlayPause(),
                          icon: const Icon(Icons.play_circle_outline_rounded, size: 16),
                          label: Text(c.s.mediaPlayPause, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                ],

                // Quick Add Spotify Playlist Form
                TextField(controller: _nameCtrl, decoration: InputDecoration(hintText: c.s.spotifyNameHint)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Directionality(
                        textDirection: TextDirection.ltr,
                        child: TextField(
                          controller: _urlCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(hintText: c.s.spotifyUrlHint),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: fc.secondary,
                        foregroundColor: fc.accentOnColor,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                      ),
                      onPressed: () {
                        c.addSpotifyPlaylist(_nameCtrl.text, _urlCtrl.text);
                        _nameCtrl.clear();
                        _urlCtrl.clear();
                      },
                      child: Text(c.s.addBtn, style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ParkingLotSheet extends StatefulWidget {
  const _ParkingLotSheet({required this.controller});
  final AppController controller;

  @override
  State<_ParkingLotSheet> createState() => _ParkingLotSheetState();
}

class _ParkingLotSheetState extends State<_ParkingLotSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return Padding(
          padding: EdgeInsets.fromLTRB(20, 12, 20, MediaQuery.of(context).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _SheetHandle(),
              Row(
                children: [
                  Icon(Icons.lightbulb_outline_rounded, color: fc.accent, size: 22),
                  const SizedBox(width: 10),
                  Text(c.s.parkingTitle, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      autofocus: true,
                      onSubmitted: (v) {
                        c.addParkingNote(v);
                        _ctrl.clear();
                      },
                      decoration: InputDecoration(hintText: c.s.parkingHint),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    style: IconButton.styleFrom(backgroundColor: fc.accent, foregroundColor: fc.accentOnColor),
                    onPressed: () {
                      c.addParkingNote(_ctrl.text);
                      _ctrl.clear();
                    },
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (c.parkingNotes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  child: Text(c.s.parkingEmpty, style: TextStyle(fontSize: 12.5, color: fc.textMuted)),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 280),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: c.parkingNotes.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) {
                      final note = c.parkingNotes[i];
                      return Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: fc.surfaceSub,
                          borderRadius: BorderRadius.circular(fc.radiusSm),
                          border: Border.all(color: fc.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: Text(note.content, style: const TextStyle(fontSize: 13))),
                            IconButton(
                              tooltip: c.s.moveToTasks,
                              icon: Icon(Icons.arrow_upward_rounded, size: 18, color: fc.secondary),
                              onPressed: () => c.convertParkingToTask(note),
                            ),
                            IconButton(
                              icon: Icon(Icons.close_rounded, size: 18, color: fc.textMuted),
                              onPressed: () => c.deleteParkingNote(note.id),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _OnboardingSheet extends StatelessWidget {
  const _OnboardingSheet({required this.controller});
  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final fc = context.fc;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const _SheetHandle(),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: fc.accentSoft,
                        borderRadius: BorderRadius.circular(fc.radiusSm),
                        border: Border.all(color: fc.accent),
                      ),
                      child: Icon(Icons.bolt_rounded, color: fc.accent, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.isArabic ? 'أهلاً بيك في مُنجِز!' : 'Welcome to Mongez!',
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          Text(c.s.appTagline, style: TextStyle(fontSize: 12.5, color: fc.textMuted)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),

                Text(c.s.languageLabel, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fc.textMuted)),
                const SizedBox(height: 8),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ar', label: Text('العربية (مصري)')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {c.langCode},
                  onSelectionChanged: (s) => c.setLanguage(s.first),
                ),

                const SizedBox(height: 16),
                Text(c.s.deviceRoleLabel, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fc.textMuted)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in [
                      (DeviceRole.phone, c.s.rolePhone),
                      (DeviceRole.tablet, c.s.roleTablet),
                      (DeviceRole.laptop, c.s.roleLaptop),
                    ])
                      ChoiceChip(
                        label: Text(
                          entry.$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: c.localRole == entry.$1 ? FontWeight.w700 : FontWeight.w500,
                            color: c.localRole == entry.$1 ? fc.accent : fc.textPrimary,
                          ),
                        ),
                        checkmarkColor: fc.accent,
                        selected: c.localRole == entry.$1,
                        selectedColor: fc.accentSoft,
                        onSelected: (_) => c.setLocalDeviceIdentity(name: c.localDeviceName, role: entry.$1),
                      ),
                  ],
                ),

                const SizedBox(height: 16),
                Text(c.s.visualStyleLabel, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: fc.textMuted)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final entry in [
                      (AppVisualStyle.obsidian, 'Aura Liquid Glass'),
                      (AppVisualStyle.warmZen, 'Warm Zen Studio'),
                      (AppVisualStyle.hardware, 'Tactile Kinetic'),
                    ])
                      ChoiceChip(
                        label: Text(
                          entry.$2,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: c.visualStyle == entry.$1 ? FontWeight.w700 : FontWeight.w500,
                            color: c.visualStyle == entry.$1 ? fc.secondary : fc.textPrimary,
                          ),
                        ),
                        checkmarkColor: fc.secondary,
                        selected: c.visualStyle == entry.$1,
                        selectedColor: fc.secondarySoft,
                        onSelected: (_) => c.setVisualStyle(entry.$1),
                      ),
                  ],
                ),

                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: fc.accent,
                      foregroundColor: fc.accentOnColor,
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(fc.radiusSm)),
                    ),
                    onPressed: () {
                      c.completeOnboarding();
                      Navigator.pop(context);
                    },
                    child: Text(
                      c.isArabic ? 'يلا نبدأ الإنجاز' : "Let's Get Started",
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
