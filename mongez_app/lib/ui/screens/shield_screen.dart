import 'package:flutter/material.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';

/// Zero-Lag Virtualized Phone Shield, Social Media App Locker & VIP WhatsApp Reader.
/// Uses CustomScrollView + SliverList.builder so scrolling 200+ Android apps runs at 120 FPS!
class ShieldScreen extends StatefulWidget {
  const ShieldScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<ShieldScreen> createState() => _ShieldScreenState();
}

class _ShieldScreenState extends State<ShieldScreen> {
  final _searchCtrl = TextEditingController();
  final _waAddCtrl = TextEditingController();
  final _waReplyCtrl = TextEditingController();
  late final TextEditingController _vipCtrl;
  String _query = '';
  int _subTab = 0; // 0 = Apps, 1 = VIP Hub, 2 = WhatsApp VIP, 3 = Quarantine
  String? _selectedWaChat;

  @override
  void initState() {
    super.initState();
    _vipCtrl = TextEditingController(text: widget.controller.vipKeywords);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _waAddCtrl.dispose();
    _waReplyCtrl.dispose();
    _vipCtrl.dispose();
    super.dispose();
  }

  Future<void> _showRecentWaChatsSheet() async {
    final c = widget.controller;
    await c.refreshRecentWaChats();
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.fc.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(context.fc.radius)),
      ),
      builder: (ctx) => AnimatedBuilder(
        animation: c,
        builder: (ctx, _) {
          final fc = ctx.fc;
          return Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 26),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: fc.borderHighlight,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                Row(
                  children: [
                    Icon(Icons.forum_rounded, color: fc.secondary, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        c.isArabic ? 'شاتات وجروبات واتساب الأخيرة' : 'Recent WhatsApp Chats & Groups',
                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                      ),
                    ),
                    IconButton(
                      onPressed: () => c.refreshRecentWaChats(),
                      icon: Icon(Icons.refresh_rounded, size: 19, color: fc.textMuted),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (c.recentWaChats.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      c.isArabic
                          ? 'أول ما توصلك أي رسالة من جروب أو شخص على واتساب هيظهر اسمه هنا تلقائياً عشان تختاره بضغطة واحدة — أو اختار مباشرة من جهات الاتصال!'
                          : 'Incoming WhatsApp chats & group names appear here automatically for 1-tap selection — or pick directly from Phone Contacts!',
                      style: TextStyle(fontSize: 12.5, color: fc.textMuted, height: 1.45),
                    ),
                  )
                else
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 280),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: c.recentWaChats.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 7),
                      itemBuilder: (_, i) {
                        final name = c.recentWaChats[i];
                        final already = c.waVipChats.any((w) => w.toLowerCase() == name.toLowerCase());
                        return InkWell(
                          borderRadius: BorderRadius.circular(fc.radiusSm),
                          onTap: () {
                            if (already) {
                              c.removeWaVipChat(name);
                            } else {
                              c.addWaVipChat(name);
                            }
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                            decoration: BoxDecoration(
                              color: already ? fc.secondarySoft : fc.surfaceSub,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(color: already ? fc.secondary : fc.border),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  already ? Icons.check_circle_rounded : Icons.add_circle_outline_rounded,
                                  size: 19,
                                  color: already ? fc.secondary : fc.textMuted,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(name, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
                                ),
                                Text(
                                  already ? (c.isArabic ? 'مُضاف ✓' : 'Added ✓') : (c.isArabic ? 'اختيار' : 'Select'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: already ? fc.secondary : fc.accent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: fc.accent,
                          foregroundColor: fc.accentOnColor,
                        ),
                        onPressed: () async {
                          Navigator.pop(ctx);
                          await c.pickContactAndAddWaVip();
                        },
                        icon: const Icon(Icons.contacts_rounded, size: 17),
                        label: Text(
                          c.isArabic ? 'من جهات الاتصال' : 'Phone Contacts',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton.icon(
                      onPressed: () => c.androidBridge.openWhatsApp(),
                      icon: const Icon(Icons.open_in_new_rounded, size: 16),
                      label: Text(c.isArabic ? 'فتح واتساب' : 'WhatsApp', style: const TextStyle(fontSize: 12)),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Future<void> _showAddCustomAppDialog() async {
    final c = widget.controller;
    final nameCtrl = TextEditingController();
    final pkgCtrl = TextEditingController();
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: ctx.fc.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(ctx.fc.radius),
          side: BorderSide(color: ctx.fc.border),
        ),
        title: Text(
          c.isArabic ? 'إضافة قاعدة تطبيق يدوياً' : 'Add App Rule',
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(hintText: 'App Name (e.g. Instagram)'),
            ),
            const SizedBox(height: 10),
            Directionality(
              textDirection: TextDirection.ltr,
              child: TextField(
                controller: pkgCtrl,
                decoration: const InputDecoration(hintText: 'Package (e.g. com.instagram.android)'),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: Text(c.s.cancelBtn)),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: ctx.fc.accent,
              foregroundColor: ctx.fc.accentOnColor,
            ),
            onPressed: () {
              c.addCustomAppRule(pkgCtrl.text, nameCtrl.text);
              Navigator.pop(ctx);
            },
            child: Text(c.s.addBtn),
          ),
        ],
      ),
    );
    nameCtrl.dispose();
    pkgCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final fc = context.fc;

    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final q = _query.trim().toLowerCase();
        final filteredApps = q.isEmpty
            ? c.managedApps
            : c.managedApps
                .where((a) => '${a.appLabel} ${a.packageName}'.toLowerCase().contains(q))
                .toList();

        // Group VIP WhatsApp chats cleanly
        final waChatNames = <String>[];
        for (final m in c.waMessages) {
          if (m.chatName.isNotEmpty && !waChatNames.contains(m.chatName)) {
            waChatNames.add(m.chatName);
          }
        }
        final activeWaChat = (_selectedWaChat != null && waChatNames.contains(_selectedWaChat))
            ? _selectedWaChat
            : (waChatNames.isNotEmpty ? waChatNames.first : null);
        final activeWaMessages = activeWaChat == null
            ? const <WhatsAppVipMessage>[]
            : c.waMessages.where((m) => m.chatName == activeWaChat).toList();

        final missingAnyPerm = c.androidBridge.isSupported &&
            (!c.androidStatus.notificationListener ||
                !c.androidStatus.dndAccess ||
                !c.androidStatus.usageStats ||
                !c.androidStatus.overlay ||
                !c.androidStatus.exactAlarm ||
                !c.androidStatus.batteryUnrestricted);

        return CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hero Summary Banner
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: fc.accentSoft,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(Icons.shield_rounded, color: fc.accent, size: 22),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        c.s.shieldTitle,
                                        style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                                      ),
                                      Text(
                                        c.isArabic
                                            ? '${c.mutedAppsCount} تطبيق مقفول · ${c.unreadQuarantineCount} في الانتظار · ${c.waMessages.length} رسالة VIP'
                                            : '${c.mutedAppsCount} locked · ${c.unreadQuarantineCount} quarantined · ${c.waMessages.length} VIP chats',
                                        style: TextStyle(fontSize: 12, color: fc.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: c.remotePhoneDnd,
                                  onChanged: (v) => c.togglePhoneDndNow(forceValue: v),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.tonalIcon(
                                  onPressed: () => c.muteAllSocialApps(),
                                  icon: const Icon(Icons.lock_rounded, size: 16),
                                  label: Text(c.s.muteAllSocial, style: const TextStyle(fontSize: 12)),
                                ),
                                OutlinedButton.icon(
                                  onPressed: () => c.allowAllApps(),
                                  icon: const Icon(Icons.lock_open_rounded, size: 16),
                                  label: Text(c.s.allowAllApps, style: const TextStyle(fontSize: 12)),
                                ),
                                FilterChip(
                                  label: Text(
                                    c.s.pickupShieldToggle,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: c.antiPickupDuringFocus ? FontWeight.w700 : FontWeight.w500,
                                      color: c.antiPickupDuringFocus ? fc.secondary : fc.textPrimary,
                                    ),
                                  ),
                                  checkmarkColor: fc.secondary,
                                  selectedColor: fc.secondarySoft,
                                  backgroundColor: fc.surfaceSub,
                                  side: BorderSide(
                                    color: c.antiPickupDuringFocus ? fc.secondary : fc.borderHighlight,
                                  ),
                                  selected: c.antiPickupDuringFocus,
                                  onSelected: c.setAntiPickupDuringFocus,
                                ),
                                if (c.androidBridge.isSupported)
                                  OutlinedButton.icon(
                                    onPressed: () => c.syncInstalledAndroidApps(),
                                    icon: const Icon(Icons.sync_rounded, size: 15),
                                    label: Text(c.s.refreshApps, style: const TextStyle(fontSize: 12)),
                                  )
                                else
                                  OutlinedButton.icon(
                                    onPressed: _showAddCustomAppDialog,
                                    icon: const Icon(Icons.add_rounded, size: 15),
                                    label: Text(
                                      c.isArabic ? 'إضافة تطبيق' : 'Add App',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),

                    // Android Native Control Permissions Bar (includes Appear on Top for Social App Lock!)
                    if (missingAnyPerm) ...[
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.verified_user_outlined, size: 17, color: fc.amber),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      c.s.androidPermsTitle,
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  IconButton(
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () => c.refreshAndroidStatus(),
                                    icon: Icon(Icons.refresh_rounded, size: 17, color: fc.textMuted),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              _PermRow(
                                label: c.s.permNotifListener,
                                granted: c.androidStatus.notificationListener,
                                grantLabel: c.s.permGrantBtn,
                                grantedLabel: c.s.permGranted,
                                onGrant: () => c.androidBridge.openPermissionSettings('notification_listener'),
                              ),
                              const SizedBox(height: 6),
                              _PermRow(
                                label: c.s.permDnd,
                                granted: c.androidStatus.dndAccess,
                                grantLabel: c.s.permGrantBtn,
                                grantedLabel: c.s.permGranted,
                                onGrant: () => c.androidBridge.openPermissionSettings('dnd'),
                              ),
                              const SizedBox(height: 6),
                              _PermRow(
                                label: c.s.permUsage,
                                granted: c.androidStatus.usageStats,
                                grantLabel: c.s.permGrantBtn,
                                grantedLabel: c.s.permGranted,
                                onGrant: () => c.androidBridge.openPermissionSettings('usage_stats'),
                              ),
                              const SizedBox(height: 6),
                              _PermRow(
                                label: c.s.permOverlay,
                                granted: c.androidStatus.overlay,
                                grantLabel: c.s.permGrantBtn,
                                grantedLabel: c.s.permGranted,
                                onGrant: () => c.androidBridge.openPermissionSettings('overlay'),
                              ),
                              const SizedBox(height: 6),
                              _PermRow(
                                label: c.s.permExactAlarm,
                                granted: c.androidStatus.exactAlarm,
                                grantLabel: c.s.permGrantBtn,
                                grantedLabel: c.s.permGranted,
                                onGrant: () => c.androidBridge.openPermissionSettings('exact_alarm'),
                              ),
                              const SizedBox(height: 6),
                              _PermRow(
                                label: c.s.permBattery,
                                granted: c.androidStatus.batteryUnrestricted,
                                grantLabel: c.s.permGrantBtn,
                                grantedLabel: c.s.permGranted,
                                onGrant: () => c.androidBridge.openPermissionSettings('battery'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 12),

                    // 4-Way Sub-Tabs: Apps · VIP Hub · WhatsApp VIP · Quarantine Box
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: fc.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: fc.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _SubTabBtn(
                              label: '${c.isArabic ? "التطبيقات" : "Apps"} (${c.managedApps.length})',
                              selected: _subTab == 0,
                              onTap: () => setState(() => _subTab = 0),
                            ),
                          ),
                          Expanded(
                            child: _SubTabBtn(
                              label: '⭐ VIP (${c.vipApps.length + c.waVipChats.length})',
                              selected: _subTab == 1,
                              accentOverride: fc.amber,
                              onTap: () => setState(() => _subTab = 1),
                            ),
                          ),
                          Expanded(
                            child: _SubTabBtn(
                              label: '${c.s.waVipTab} (${c.waMessages.length})',
                              selected: _subTab == 2,
                              accentOverride: fc.secondary,
                              onTap: () => setState(() => _subTab = 2),
                            ),
                          ),
                          Expanded(
                            child: _SubTabBtn(
                              label: '${c.s.quarantineTitle} (${c.unreadQuarantineCount})',
                              selected: _subTab == 3,
                              onTap: () => setState(() => _subTab = 3),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 10),

                    // Tab-specific header controls
                    if (_subTab == 0)
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: InputDecoration(
                          prefixIcon: Icon(Icons.search_rounded, size: 18, color: fc.textMuted),
                          hintText: c.s.searchAppsHint,
                        ),
                      )
                    else if (_subTab == 1)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.star_rounded, size: 19, color: fc.amber),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      c.isArabic ? 'عمود VIP — التطبيقات وجروبات واتساب المستثناة' : 'VIP Hub — Allowed Apps & WhatsApp Pass-Through',
                                      style: MongezTypography.title(fc.textPrimary),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Text(
                                c.isArabic
                                    ? 'أي تطبيق تعمله VIP يظهر هنا فوراً، وكل شات أو جروب واتساب تقدر تختار يظهر في الإشعارات العلوية أو داخل مُنجِز فقط.'
                                    : 'Every VIP app appears here automatically. For WhatsApp chats & groups, choose Upper Notification Shade or Inside Mongez Only.',
                                style: MongezTypography.body(fc.textMuted),
                              ),
                            ],
                          ),
                        ),
                      )
                    else if (_subTab == 2)
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.chat_rounded, size: 18, color: fc.secondary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      c.s.waVipTitle,
                                      style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // 1-Tap Native Pickers: Phone Contacts + Recent WhatsApp Chats/Groups + Open WhatsApp
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: fc.secondary,
                                      foregroundColor: fc.accentOnColor,
                                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                    ),
                                    onPressed: () => c.pickContactAndAddWaVip(),
                                    icon: const Icon(Icons.contacts_rounded, size: 16),
                                    label: Text(
                                      c.isArabic ? 'اختيار من جهات الاتصال' : 'Pick Contact',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  FilledButton.tonalIcon(
                                    onPressed: _showRecentWaChatsSheet,
                                    icon: const Icon(Icons.forum_rounded, size: 16),
                                    label: Text(
                                      c.isArabic
                                          ? 'شاتات وجروبات واتساب (${c.recentWaChats.length})'
                                          : 'WhatsApp Chats (${c.recentWaChats.length})',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                    ),
                                  ),
                                  if (c.androidBridge.isSupported)
                                    OutlinedButton.icon(
                                      onPressed: () => c.androidBridge.openWhatsApp(),
                                      icon: const Icon(Icons.open_in_new_rounded, size: 15),
                                      label: Text(
                                        c.isArabic ? 'فتح واتساب' : 'Open WhatsApp',
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextField(
                                      controller: _waAddCtrl,
                                      onSubmitted: (v) {
                                        c.addWaVipChat(v);
                                        _waAddCtrl.clear();
                                      },
                                      decoration: InputDecoration(hintText: c.s.waVipHint),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton.filled(
                                    style: IconButton.styleFrom(
                                      backgroundColor: fc.secondary,
                                      foregroundColor: fc.accentOnColor,
                                    ),
                                    onPressed: () {
                                      c.addWaVipChat(_waAddCtrl.text);
                                      _waAddCtrl.clear();
                                    },
                                    icon: const Icon(Icons.add_rounded),
                                  ),
                                ],
                              ),
                              if (c.waVipChats.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    for (final name in c.waVipChats)
                                      InputChip(
                                        avatar: Icon(Icons.person_rounded, size: 15, color: fc.secondary),
                                        label: Text(name, style: const TextStyle(fontSize: 12)),
                                        onDeleted: () => c.removeWaVipChat(name),
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      )
                    else
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: _vipCtrl,
                            onSubmitted: c.setVipKeywords,
                            decoration: InputDecoration(
                              labelText: c.s.vipKeywordsTitle,
                              hintText: c.s.vipKeywordsHint,
                              suffixIcon: IconButton(
                                onPressed: () => c.setVipKeywords(_vipCtrl.text),
                                icon: Icon(Icons.check_rounded, color: fc.secondary),
                              ),
                            ),
                          ),
                          if (c.unreadQuarantineCount > 0)
                            Align(
                              alignment: AlignmentDirectional.centerEnd,
                              child: TextButton(
                                onPressed: c.markAllQuarantinedRead,
                                child: Text(c.s.clearQuarantine, style: TextStyle(color: fc.accent)),
                              ),
                            ),
                        ],
                      ),
                  ],
                ),
              ),
            ),

            // ========== TAB 0: INSTALLED APPS & SOCIAL MEDIA LOCK ==========
            if (_subTab == 0)
              filteredApps.isEmpty
                  ? SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Center(
                          child: Text(
                            c.isArabic ? 'جاري تحميل تطبيقات الموبايل...' : 'Syncing installed apps...',
                            style: TextStyle(color: fc.textMuted),
                          ),
                        ),
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                      sliver: SliverList.builder(
                        itemCount: filteredApps.length,
                        itemBuilder: (ctx, i) => _AppRuleTile(
                          app: filteredApps[i],
                          vipLabel: c.s.vipBadge,
                          onToggleMute: () => c.toggleAppMuted(filteredApps[i].packageName),
                          onToggleVip: () => c.toggleAppVip(filteredApps[i].packageName),
                        ),
                      ),
                    )

            // ========== TAB 1: DEDICATED VIP HUB (VIP APPS + WHATSAPP GROUP PASS-THROUGH) ==========
            else if (_subTab == 1)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        c.isArabic ? '⭐ التطبيقات المستثناة (VIP Apps · ${c.vipApps.length})' : '⭐ VIP Apps (${c.vipApps.length})',
                        style: MongezTypography.title(fc.textPrimary),
                      ),
                      const SizedBox(height: 8),
                      if (c.vipApps.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              c.isArabic
                                  ? 'مفيش تطبيقات VIP حالياً — اضغط على زر VIP بجانب أي تطبيق في تبويب "التطبيقات" عشان يظهر هنا.'
                                  : 'No VIP apps yet — tap VIP next to any app in the Apps tab and it will appear here immediately.',
                              style: MongezTypography.body(fc.textMuted),
                            ),
                          ),
                        )
                      else
                        for (final app in c.vipApps)
                          _AppRuleTile(
                            app: app,
                            vipLabel: c.s.vipBadge,
                            onToggleMute: () => c.toggleAppMuted(app.packageName),
                            onToggleVip: () => c.toggleAppVip(app.packageName),
                          ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              c.isArabic
                                  ? '💬 استثناءات جروبات وشاتات واتساب (${c.waVipChats.length})'
                                  : '💬 WhatsApp Chats & Groups (${c.waVipChats.length})',
                              style: MongezTypography.title(fc.textPrimary),
                            ),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: _showRecentWaChatsSheet,
                            icon: const Icon(Icons.forum_rounded, size: 16),
                            label: Text(c.isArabic ? 'اختيار جروب/شات' : 'Pick Chat/Group', style: const TextStyle(fontSize: 12)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (c.waVipChats.isEmpty)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              c.isArabic
                                  ? 'ضيف أي شخص أو جروب واتساب عشان تسمح لإشعاراته بالظهور في الشريط العلوي أو داخل مُنجِز.'
                                  : 'Add any WhatsApp person or group to allow their messages in the upper notification shade or inside Mongez.',
                              style: MongezTypography.body(fc.textMuted),
                            ),
                          ),
                        )
                      else
                        for (final chat in c.waVipChats)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: fc.surface,
                                borderRadius: BorderRadius.circular(fc.radiusSm),
                                border: Border.all(
                                  color: c.isWaUpperPassThrough(chat) ? fc.secondary : fc.border,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    c.isWaUpperPassThrough(chat) ? Icons.notifications_active_rounded : Icons.chat_bubble_outline_rounded,
                                    size: 19,
                                    color: c.isWaUpperPassThrough(chat) ? fc.secondary : fc.accent,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      chat,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: MongezTypography.body(fc.textPrimary, weight: FontWeight.w700),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () => c.toggleWaUpperPassThrough(chat),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: c.isWaUpperPassThrough(chat) ? fc.secondarySoft : fc.accentSoft,
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        c.isWaUpperPassThrough(chat)
                                            ? (c.isArabic ? '🔔 إشعار علوي' : '🔔 Upper Shade')
                                            : (c.isArabic ? '💬 داخل مُنجِز' : '💬 In-App Only'),
                                        style: MongezTypography.label(
                                          c.isWaUpperPassThrough(chat) ? fc.secondary : fc.accent,
                                          weight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: c.s.deleteBtn,
                                    visualDensity: VisualDensity.compact,
                                    iconSize: 17,
                                    onPressed: () => c.removeWaVipChat(chat),
                                    icon: Icon(Icons.close_rounded, color: fc.textMuted),
                                  ),
                                ],
                              ),
                            ),
                          ),
                    ],
                  ),
                ),
              )

            // ========== TAB 2: VIP WHATSAPP CHATS VIEWER & DIRECT REPLY ==========
            else if (_subTab == 2)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 28),
                sliver: SliverToBoxAdapter(
                  child: activeWaChat == null
                      ? Card(
                          child: Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Icon(Icons.mark_chat_read_outlined, size: 38, color: fc.secondary),
                                const SizedBox(height: 10),
                                Text(
                                  c.s.waVipEmpty,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(fontSize: 12.5, color: fc.textMuted, height: 1.5),
                                ),
                              ],
                            ),
                          ),
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Chat Selector Chips
                            SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                children: [
                                  for (final chat in waChatNames)
                                    Padding(
                                      padding: const EdgeInsetsDirectional.only(end: 8),
                                      child: ChoiceChip(
                                        label: Text(
                                          chat,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: activeWaChat == chat ? FontWeight.w700 : FontWeight.w500,
                                            color: activeWaChat == chat ? fc.secondary : fc.textPrimary,
                                          ),
                                        ),
                                        checkmarkColor: fc.secondary,
                                        selectedColor: fc.secondarySoft,
                                        backgroundColor: fc.surfaceSub,
                                        side: BorderSide(
                                          color: activeWaChat == chat ? fc.secondary : fc.borderHighlight,
                                        ),
                                        selected: activeWaChat == chat,
                                        onSelected: (_) => setState(() => _selectedWaChat = chat),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor: fc.secondarySoft,
                                          child: Text(
                                            activeWaChat.characters.first.toUpperCase(),
                                            style: TextStyle(
                                              fontSize: 13,
                                              fontWeight: FontWeight.w800,
                                              color: fc.secondary,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Text(
                                            activeWaChat,
                                            style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: c.s.deleteBtn,
                                          onPressed: () => c.clearWaChat(activeWaChat),
                                          icon: Icon(Icons.delete_sweep_outlined, size: 19, color: fc.textMuted),
                                        ),
                                      ],
                                    ),
                                    const Divider(height: 18),
                                    // Messages chronologically (oldest -> newest)
                                    for (final m in activeWaMessages.reversed)
                                      Align(
                                        alignment: m.isFromMe
                                            ? AlignmentDirectional.centerEnd
                                            : AlignmentDirectional.centerStart,
                                        child: Container(
                                          constraints: const BoxConstraints(maxWidth: 420),
                                          margin: const EdgeInsets.only(bottom: 8),
                                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                                          decoration: BoxDecoration(
                                            color: m.isFromMe ? fc.accentSoft : fc.surfaceSub,
                                            borderRadius: BorderRadius.circular(fc.radiusSm),
                                            border: Border.all(
                                              color: m.isFromMe
                                                  ? fc.accent.withValues(alpha: 0.45)
                                                  : fc.border,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment: CrossAxisAlignment.start,
                                            children: [
                                              if (!m.isFromMe && m.sender.isNotEmpty && m.sender != m.chatName)
                                                Padding(
                                                  padding: const EdgeInsets.only(bottom: 2),
                                                  child: Text(
                                                    m.sender,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: fc.secondary,
                                                    ),
                                                  ),
                                                ),
                                              Text(m.body, style: const TextStyle(fontSize: 13, height: 1.4)),
                                              const SizedBox(height: 3),
                                              Directionality(
                                                textDirection: TextDirection.ltr,
                                                child: Text(
                                                  '${m.receivedAt.hour.toString().padLeft(2, '0')}:${m.receivedAt.minute.toString().padLeft(2, '0')}',
                                                  style: TextStyle(
                                                    fontFamily: 'MongezMono',
                                                    fontSize: 10,
                                                    color: fc.textMuted,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    const SizedBox(height: 8),
                                    // Direct Reply Box (Replies via Android RemoteInput or LAN!)
                                    Row(
                                      children: [
                                        Expanded(
                                          child: TextField(
                                            controller: _waReplyCtrl,
                                            onSubmitted: (v) async {
                                              await c.replyToWaChat(activeWaChat, v);
                                              _waReplyCtrl.clear();
                                            },
                                            decoration: InputDecoration(hintText: c.s.waReplyHint),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        IconButton.filled(
                                          style: IconButton.styleFrom(
                                            backgroundColor: fc.secondary,
                                            foregroundColor: fc.accentOnColor,
                                          ),
                                          onPressed: () async {
                                            await c.replyToWaChat(activeWaChat, _waReplyCtrl.text);
                                            _waReplyCtrl.clear();
                                          },
                                          icon: const Icon(Icons.send_rounded, size: 18),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              )

            // ========== TAB 2: QUARANTINE BOX (Sorted by On-Device Urgency v5.0) ==========
            else if (c.quarantined.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Center(
                    child: Text(c.s.quarantineEmpty, style: MongezTypography.body(fc.textMuted)),
                  ),
                ),
              )
            else
              Builder(
                builder: (context) {
                  final sortedQ = c.sortedQuarantinedByUrgency;
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 28),
                    sliver: SliverList.builder(
                      itemCount: sortedQ.length,
                      itemBuilder: (ctx, i) {
                        final qItem = sortedQ[i];
                        final urgency = c.urgencyScoreFor(qItem);
                        final isUrgent = urgency >= 55;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Container(
                            padding: const EdgeInsets.all(13),
                            decoration: BoxDecoration(
                              color: fc.surface,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(
                                color: isUrgent
                                    ? fc.danger.withValues(alpha: 0.6)
                                    : (qItem.isRead ? fc.border : fc.accent.withValues(alpha: 0.55)),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    if (isUrgent) ...[
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                        margin: const EdgeInsetsDirectional.only(end: 7),
                                        decoration: BoxDecoration(
                                          color: fc.dangerSoft,
                                          borderRadius: BorderRadius.circular(999),
                                        ),
                                        child: Text(
                                          c.isArabic ? 'عاجل' : 'Urgent',
                                          style: MongezTypography.label(fc.danger, weight: FontWeight.w800),
                                        ),
                                      ),
                                    ],
                                    Expanded(
                                      child: Text(
                                        '${qItem.appLabel}${qItem.sender.isNotEmpty ? " · ${qItem.sender}" : ""}',
                                        style: MongezTypography.body(fc.textPrimary, weight: FontWeight.w700),
                                      ),
                                    ),
                                    Directionality(
                                      textDirection: TextDirection.ltr,
                                      child: Text(
                                        '${qItem.receivedAt.hour.toString().padLeft(2, '0')}:${qItem.receivedAt.minute.toString().padLeft(2, '0')}',
                                        style: MongezTypography.mono(fc.textMuted, size: 11),
                                      ),
                                    ),
                                  ],
                                ),
                                if (qItem.bodyPreview.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    qItem.bodyPreview,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: MongezTypography.body(fc.textMuted),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
          ],
        );
      },
    );
  }
}

class _AppRuleTile extends StatelessWidget {
  const _AppRuleTile({
    required this.app,
    required this.vipLabel,
    required this.onToggleMute,
    required this.onToggleVip,
  });

  final ManagedApp app;
  final String vipLabel;
  final VoidCallback onToggleMute;
  final VoidCallback onToggleVip;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final badgeColor = switch (app.category) {
      'Chat' => fc.secondary,
      'Social' => fc.danger,
      'Work' => const Color(0xFF38BDF8),
      _ => fc.accent,
    };
    final letter = app.appLabel.isNotEmpty ? app.appLabel.characters.first.toUpperCase() : 'A';

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: fc.surface,
          borderRadius: BorderRadius.circular(fc.radiusSm),
          border: Border.all(
            color: app.isMuted ? fc.danger.withValues(alpha: 0.42) : fc.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    badgeColor.withValues(alpha: 0.30),
                    fc.accent.withValues(alpha: 0.14),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: badgeColor.withValues(alpha: 0.42)),
              ),
              alignment: Alignment.center,
              child: Text(
                letter,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: badgeColor),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    app.appLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                  ),
                  Text(
                    app.blockedCount > 0 ? '${app.category} · ${app.blockedCount} blocked' : app.category,
                    style: TextStyle(fontSize: 11.5, color: fc.textMuted),
                  ),
                ],
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(999),
              onTap: onToggleVip,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: app.isVip ? fc.secondarySoft : Colors.transparent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  vipLabel,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: app.isVip ? fc.secondary : fc.textMuted,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 4),
            Switch(value: app.isMuted, onChanged: (_) => onToggleMute()),
          ],
        ),
      ),
    );
  }
}

class _SubTabBtn extends StatelessWidget {
  const _SubTabBtn({
    required this.label,
    required this.selected,
    required this.onTap,
    this.accentOverride,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? accentOverride;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    final activeColor = accentOverride ?? fc.accent;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? activeColor.withValues(alpha: 0.16) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
            color: selected ? activeColor : fc.textMuted,
          ),
        ),
      ),
    );
  }
}

class _PermRow extends StatelessWidget {
  const _PermRow({
    required this.label,
    required this.granted,
    required this.grantLabel,
    required this.grantedLabel,
    required this.onGrant,
  });

  final String label;
  final bool granted;
  final String grantLabel;
  final String grantedLabel;
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    final fc = context.fc;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: fc.surfaceSub,
        borderRadius: BorderRadius.circular(fc.radiusSm),
        border: Border.all(
          color: granted ? fc.secondary.withValues(alpha: 0.45) : fc.border,
        ),
      ),
      child: Row(
        children: [
          Icon(
            granted ? Icons.check_circle_rounded : Icons.error_outline_rounded,
            size: 17,
            color: granted ? fc.secondary : fc.amber,
          ),
          const SizedBox(width: 9),
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
          const SizedBox(width: 6),
          if (granted)
            Text(
              grantedLabel,
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fc.secondary),
            )
          else
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: fc.accent,
                foregroundColor: fc.accentOnColor,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              ),
              onPressed: onGrant,
              child: Text(grantLabel, style: const TextStyle(fontSize: 11.5)),
            ),
        ],
      ),
    );
  }
}
