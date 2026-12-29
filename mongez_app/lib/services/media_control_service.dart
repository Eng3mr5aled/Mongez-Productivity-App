import 'dart:io';
import 'package:url_launcher/url_launcher.dart';
import 'android_bridge.dart';

/// Cross-platform Spotify launcher & OS media play/pause controller
/// for Windows 11 64-bit and Android.
class MediaControlService {
  MediaControlService(this.androidBridge);
  final AndroidBridge androidBridge;

  /// Opens a Spotify playlist/album/track directly in the native Spotify app
  /// (falling back to web URL if Spotify desktop/mobile app is not installed).
  Future<bool> openSpotifyUri(String uriOrUrl) async {
    final trimmed = uriOrUrl.trim();
    if (trimmed.isEmpty) return false;

    String nativeUri = trimmed;
    final match = RegExp(
      r'open\.spotify\.com/(playlist|album|track|show)/([A-Za-z0-9]+)',
    ).firstMatch(trimmed);
    if (match != null) {
      nativeUri = 'spotify:${match.group(1)}:${match.group(2)}';
    }

    if (Platform.isWindows) {
      try {
        final res = await Process.run(
          'cmd',
          ['/c', 'start', '', nativeUri],
          runInShell: false,
        );
        if (res.exitCode == 0) return true;
      } catch (_) {}
    }

    final nativeParsed = Uri.tryParse(nativeUri);
    if (nativeParsed != null && await canLaunchUrl(nativeParsed)) {
      return launchUrl(nativeParsed, mode: LaunchMode.externalApplication);
    }

    final webParsed = Uri.tryParse(trimmed);
    if (webParsed != null) {
      return launchUrl(webParsed, mode: LaunchMode.externalApplication);
    }
    return false;
  }

  /// Sends a real OS-level media Play/Pause key event to control Spotify
  /// cleanly without needing a paid Spotify Developer OAuth client.
  Future<void> sendMediaPlayPause({bool? forcePlay}) async {
    if (Platform.isAndroid) {
      await androidBridge.dispatchMediaControl(
        forcePlay == null
            ? 'play_pause'
            : (forcePlay ? 'play' : 'pause'),
      );
      return;
    }

    if (Platform.isWindows) {
      // Uses Win32 user32.dll keybd_event with VK_MEDIA_PLAY_PAUSE (0xB3)
      const psScript = r'''
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public class MediaKey {
  [DllImport("user32.dll")]
  public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);
  public static void PlayPause() {
    keybd_event(0xB3, 0, 0, UIntPtr.Zero);
    keybd_event(0xB3, 0, 2, UIntPtr.Zero);
  }
}
"@
[MediaKey]::PlayPause()
''';
      try {
        await Process.run(
          'powershell',
          ['-NoProfile', '-WindowStyle', 'Hidden', '-Command', psScript],
        );
      } catch (_) {}
    }
  }

  /// Opens a synced Samsung Notes PDF/image file with the native OS viewer.
  Future<void> openLocalFile(String filePath) async {
    if (filePath.isEmpty || !File(filePath).existsSync()) return;
    if (Platform.isWindows) {
      try {
        await Process.run('cmd', ['/c', 'start', '', filePath]);
        return;
      } catch (_) {}
    }
    final uri = Uri.file(filePath);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }
}
