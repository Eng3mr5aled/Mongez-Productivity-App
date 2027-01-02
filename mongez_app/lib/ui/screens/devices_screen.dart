import 'dart:async';
import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/design_tokens.dart';
import '../../core/utils/aes_gcm.dart';
import '../../data/models/models.dart';
import '../../state/app_controller.dart';

class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends State<DevicesScreen> {
  final _hostCtrl = TextEditingController();
  final _portCtrl = TextEditingController(text: '45892');
  final _pinCtrl = TextEditingController();
  late final TextEditingController _nameCtrl;
  bool _pairing = false;
  String? _pairFeedback;
  Timer? _pinCountdownTimer;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.controller.localDeviceName);
    // Avoid infinite periodic timers inside Flutter widget tests
    if (!WidgetsBinding.instance.runtimeType.toString().contains('Test')) {
      _pinCountdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _pinCountdownTimer?.cancel();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _pinCtrl.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _doPair() async {
    setState(() {
      _pairing = true;
      _pairFeedback = null;
    });
    final ok = await widget.controller.pairWithDevice(
      host: _hostCtrl.text,
      port: int.tryParse(_portCtrl.text) ?? 45892,
      pin: _pinCtrl.text,
    );
    if (!mounted) return;
    setState(() {
      _pairing = false;
      _pairFeedback = ok
          ? (widget.controller.isArabic
              ? 'تم ربط الجهاز ومزامنته بنجاح!'
              : 'Device paired and synced successfully!')
          : (widget.controller.isArabic
              ? 'فشل الربط — اتأكد إن الجهازين على نفس الواي فاي والكود صح.'
              : 'Pairing failed — verify both devices share Wi-Fi and PIN matches.');
      if (ok) _pinCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    return AnimatedBuilder(
      animation: c,
      builder: (context, _) {
        final fc = context.fc;
        final isWide = MediaQuery.of(context).size.width >= 960;

        final thisDeviceCard = Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  c.s.thisDevice,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _nameCtrl,
                        decoration: InputDecoration(
                          labelText: c.isArabic ? 'اسم الجهاز' : 'Device Name',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: fc.accent,
                        foregroundColor: fc.accentOnColor,
                      ),
                      onPressed: () => c.setLocalDeviceIdentity(
                        name: _nameCtrl.text,
                        role: c.localRole,
                      ),
                      child: Text(c.s.saveBtn),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  c.s.deviceRoleLabel,
                  style: TextStyle(fontSize: 12, color: fc.textMuted),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final r in DeviceRole.values)
                      ChoiceChip(
                        label: Text(
                          _roleLabel(c, r),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: c.localRole == r ? FontWeight.w700 : FontWeight.w500,
                            color: c.localRole == r ? fc.accent : fc.textPrimary,
                          ),
                        ),
                        checkmarkColor: fc.accent,
                        selectedColor: fc.accentSoft,
                        backgroundColor: fc.surfaceSub,
                        side: BorderSide(
                          color: c.localRole == r ? fc.accent : fc.borderHighlight,
                        ),
                        selected: c.localRole == r,
                        onSelected: (_) => c.setLocalDeviceIdentity(
                          name: _nameCtrl.text,
                          role: r,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 16),

                // Responsive QR Code & Pairing PIN block (ZERO overflow on any width!)
                LayoutBuilder(
                  builder: (_, box) {
                    final sideBySide = box.maxWidth >= 380;
                    final qrBox = Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: QrImageView(
                        data: c.lanSync.qrPairingPayload,
                        size: sideBySide ? 124 : 138,
                        backgroundColor: Colors.white,
                      ),
                    );

                    final hubInfo = Column(
                      crossAxisAlignment: sideBySide
                          ? CrossAxisAlignment.start
                          : CrossAxisAlignment.center,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.wifi_tethering_rounded, size: 17, color: fc.secondary),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                c.s.serverRunning,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: fc.secondary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: fc.secondarySoft,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.lock_rounded, size: 12, color: fc.secondary),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  '${c.s.lanEncryptedBadge} · PBKDF2 + Anti-Replay',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: MongezTypography.label(fc.secondary, weight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: fc.surfaceSub,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(color: fc.border),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: SelectableText(
                                '${c.lanSync.localIp}:${c.lanSync.serverPort}',
                                style: const TextStyle(
                                  fontFamily: 'MongezMono',
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Directionality(
                          textDirection: TextDirection.ltr,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: fc.accentSoft,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(color: fc.accent),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      'PIN: ${c.lanSync.activePairingPin}',
                                      style: TextStyle(
                                        fontFamily: 'MongezMono',
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.5,
                                        color: fc.accent,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                                  padding: EdgeInsets.zero,
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    c.lanSync.regeneratePin();
                                    setState(() {});
                                  },
                                  icon: Icon(Icons.refresh_rounded, size: 17, color: fc.accent),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          c.lanSync.isPairingLocked
                              ? (c.isArabic ? '🔒 محاولات خاطئة كثيرة — موقوف 5 دقائق' : '🔒 Too many bad PINs — locked 5m')
                              : (c.isArabic
                                  ? 'ينتهي الكود خلال ${c.lanSync.pairingPinSecondsLeft}ث · مفتاح QR 256-bit'
                                  : 'PIN rotates in ${c.lanSync.pairingPinSecondsLeft}s · 256-bit QR key'),
                          style: MongezTypography.label(
                            c.lanSync.isPairingLocked ? fc.danger : fc.textMuted,
                          ),
                        ),
                      ],
                    );

                    if (sideBySide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          qrBox,
                          const SizedBox(width: 16),
                          Expanded(child: hubInfo),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Center(child: qrBox),
                        const SizedBox(height: 14),
                        hubInfo,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );

        final connectAndPaired = Column(
          children: [
            // Pair with another device
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.s.scanOrConnect,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),

                    if (c.discoveredPeers.isNotEmpty) ...[
                      Text(
                        c.s.discoveredDevices,
                        style: TextStyle(
                          fontSize: 12,
                          color: fc.secondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (final peer in c.discoveredPeers)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(fc.radiusSm),
                            onTap: () {
                              _hostCtrl.text = peer.host;
                              _portCtrl.text = peer.port.toString();
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                              decoration: BoxDecoration(
                                color: fc.secondarySoft,
                                borderRadius: BorderRadius.circular(fc.radiusSm),
                                border: Border.all(color: fc.secondary),
                              ),
                              child: Row(
                                children: [
                                  Icon(_roleIcon(peer.role), size: 18, color: fc.secondary),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      '${peer.name} (${peer.host}:${peer.port})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    c.isArabic ? 'اختار' : 'Fill',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: fc.secondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                    ],

                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        children: [
                          Expanded(
                            flex: 3,
                            child: TextField(
                              controller: _hostCtrl,
                              keyboardType: TextInputType.url,
                              decoration: InputDecoration(hintText: c.s.ipHint),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 1,
                            child: TextField(
                              controller: _portCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(hintText: 'Port'),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Directionality(
                            textDirection: TextDirection.ltr,
                            child: TextField(
                              controller: _pinCtrl,
                              keyboardType: TextInputType.number,
                              decoration: InputDecoration(hintText: c.s.pinHint),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: fc.accent,
                            foregroundColor: fc.accentOnColor,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
                          ),
                          onPressed: _pairing ? null : _doPair,
                          icon: const Icon(Icons.link_rounded, size: 18),
                          label: Text(
                            c.s.connectBtn,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    if (_pairFeedback != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        _pairFeedback!,
                        style: TextStyle(fontSize: 12.5, color: fc.secondary),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Paired Devices List
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${c.s.pairedDevicesTitle} (${c.pairedDevices.length})',
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 12),
                    if (c.pairedDevices.isEmpty)
                      Text(
                        c.s.noPairedYet,
                        style: TextStyle(fontSize: 12.5, color: fc.textMuted),
                      )
                    else
                      for (final d in c.pairedDevices)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: fc.surfaceSub,
                              borderRadius: BorderRadius.circular(fc.radiusSm),
                              border: Border.all(
                                color: c.onlineDeviceIds.contains(d.id)
                                    ? fc.secondary
                                    : fc.border,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  _roleIcon(d.role),
                                  color: c.onlineDeviceIds.contains(d.id)
                                      ? fc.secondary
                                      : fc.textMuted,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        d.name,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${d.host}:${d.port} · ${c.onlineDeviceIds.contains(d.id) ? (c.isArabic ? "متوصل لايف" : "Online") : (c.isArabic ? "غير متصل" : "Offline")}'
                                        '${d.batteryLevel >= 0 ? " · ${d.batteryLevel}%" : ""}'
                                        ' · ID: ${AesGcm256.deviceFingerprint(d.sharedSecret)}',
                                        style: TextStyle(fontSize: 11.5, color: fc.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  onPressed: () => c.removePairedDevice(d.id),
                                  icon: Icon(Icons.link_off_rounded, size: 18, color: fc.danger),
                                ),
                              ],
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          ],
        );

        return SingleChildScrollView(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                c.s.devicesTitle,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                c.s.devicesSubtitle,
                style: TextStyle(fontSize: 12.5, color: fc.textMuted),
              ),
              const SizedBox(height: 16),
              isWide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 5, child: thisDeviceCard),
                        const SizedBox(width: 18),
                        Expanded(flex: 7, child: connectAndPaired),
                      ],
                    )
                  : Column(
                      children: [
                        thisDeviceCard,
                        const SizedBox(height: 16),
                        connectAndPaired,
                      ],
                    ),
            ],
          ),
        );
      },
    );
  }

  String _roleLabel(AppController c, DeviceRole role) {
    switch (role) {
      case DeviceRole.laptop:
        return c.s.roleLaptop;
      case DeviceRole.tablet:
        return c.s.roleTablet;
      case DeviceRole.phone:
        return c.s.rolePhone;
    }
  }

  IconData _roleIcon(DeviceRole role) {
    switch (role) {
      case DeviceRole.laptop:
        return Icons.laptop_windows_rounded;
      case DeviceRole.tablet:
        return Icons.tablet_android_rounded;
      case DeviceRole.phone:
        return Icons.smartphone_rounded;
    }
  }
}
