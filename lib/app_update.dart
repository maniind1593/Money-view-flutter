import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import 'update_file_stub.dart'
    if (dart.library.io) 'update_file_io.dart' as update_file;

class AppUpdateService extends ChangeNotifier {
  static const _latestReleaseApi =
      'https://api.github.com/repos/maniind1593/Money-view-flutter/releases/latest';
  static const _lastNotifiedKey = 'last_update_notification_tag';

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  String currentVersion = 'Checking…';
  String? latestVersion;
  String? releaseNotes;
  String? releaseUrl;
  String? apkUrl;
  String? error;
  bool checking = false;
  bool downloading = false;
  bool installing = false;
  double downloadProgress = 0;
  int downloadBytesReceived = 0;
  int? downloadTotalBytes;
  bool updateAvailable = false;

  Future<void> initialize() async {
    final package = await PackageInfo.fromPlatform();
    currentVersion = package.version;
    const android = AndroidInitializationSettings('@mipmap/ic_launcher');
    if (kIsWeb) {
      notifyListeners();
      return;
    }
    await _notifications.initialize(
      const InitializationSettings(android: android),
    );
    if (defaultTargetPlatform == TargetPlatform.android) {
      await Workmanager().initialize(updateCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        'pocket-money-update-check',
        'checkForPocketMoneyUpdate',
        frequency: const Duration(hours: 12),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingWorkPolicy.keep,
      );
    }
    final androidPlugin = _notifications
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.requestNotificationsPermission();
    notifyListeners();
  }

  Future<void> checkForUpdates({bool notifyUser = true}) async {
    if (checking || kIsWeb) return;
    checking = true;
    error = null;
    notifyListeners();
    try {
      if (currentVersion == 'Checking…') {
        final package = await PackageInfo.fromPlatform();
        currentVersion = package.version;
      }
      final response = await http.get(
        Uri.parse(_latestReleaseApi),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
        },
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode == 404) {
        // A public repository with no published GitHub Release returns 404 here.
        // Keep the updater healthy; the existing tag-triggered release workflow
        // will make the endpoint available as soon as the first release is published.
        latestVersion = currentVersion;
        releaseNotes = null;
        releaseUrl = null;
        apkUrl = null;
        updateAvailable = false;
        error = null;
        return;
      }
      if (response.statusCode == 403) {
        throw StateError(
          'GitHub temporarily blocked the release check (HTTP 403). Try again later.',
        );
      }
      if (response.statusCode != 200) {
        throw StateError('GitHub returned HTTP ${response.statusCode}.');
      }
      final release = jsonDecode(response.body) as Map<String, dynamic>;
      final tag = (release['tag_name'] ?? '').toString();
      final version = tag.replaceFirst(RegExp(r'^[vV]'), '');
      final assets = (release['assets'] as List<dynamic>? ?? []);
      final apkAssets = assets.cast<Map<String, dynamic>>().where((asset) {
        final name = (asset['name'] ?? '').toString().toLowerCase();
        return name.endsWith('.apk') &&
            (asset['browser_download_url'] is String);
      }).toList();
      final apk = apkAssets.isEmpty ? null : apkAssets.first;

      latestVersion = version;
      releaseNotes = (release['body'] ?? '').toString().trim();
      releaseUrl = release['html_url']?.toString();
      apkUrl = apk?['browser_download_url']?.toString();
      updateAvailable = _compareVersions(version, currentVersion) > 0;
      if (updateAvailable && apkUrl == null) {
        error = 'A new release exists, but its APK asset is not attached yet.';
      }
      if (notifyUser && updateAvailable && apkUrl != null) {
        await _notifyNewVersion(tag, version);
      }
    } catch (exception) {
      error = 'Update check failed: $exception';
    } finally {
      checking = false;
      notifyListeners();
    }
  }

  Future<void> _notifyNewVersion(String tag, String version) async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getString(_lastNotifiedKey) == tag) return;
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'app_updates',
        'App updates',
        channelDescription: 'Notifications when a new app version is available',
        importance: Importance.high,
        priority: Priority.high,
      ),
    );
    await _notifications.show(
      7201,
      'Pocket Money update available',
      'Version $version is ready to download.',
      details,
    );
    await prefs.setString(_lastNotifiedKey, tag);
  }

  Future<void> downloadAndInstall() async {
    final url = apkUrl;
    if (url == null || downloading || kIsWeb) return;
    downloading = true;
    installing = false;
    downloadProgress = 0;
    downloadBytesReceived = 0;
    downloadTotalBytes = null;
    error = null;
    notifyListeners();

    final client = http.Client();
    try {
      final request = http.Request('GET', Uri.parse(url));
      final response = await client.send(request).timeout(
        const Duration(minutes: 3),
      );
      if (response.statusCode != 200) {
        throw StateError('APK download failed (${response.statusCode}).');
      }

      final totalBytes = response.contentLength;
      downloadTotalBytes = totalBytes != null && totalBytes > 0
          ? totalBytes
          : null;
      final bytes = <int>[];
      await for (final chunk in response.stream.timeout(
        const Duration(minutes: 3),
      )) {
        bytes.addAll(chunk);
        downloadBytesReceived += chunk.length;
        if (downloadTotalBytes != null) {
          downloadProgress = (downloadBytesReceived / downloadTotalBytes!)
              .clamp(0.0, 1.0);
        }
        notifyListeners();
      }
      if (bytes.isEmpty) {
        throw StateError('The downloaded APK is empty.');
      }
      downloadProgress = 1;
      notifyListeners();

      final filePath = await update_file.saveDownloadedApk(bytes);
      installing = true;
      notifyListeners();
      final result = await OpenFilex.open(
        filePath,
        type: 'application/vnd.android.package-archive',
      );
      if (result.type != ResultType.done) {
        throw Exception(result.message);
      }
    } catch (exception) {
      error = 'Could not download or open the installer: $exception';
    } finally {
      client.close();
      downloading = false;
      installing = false;
      notifyListeners();
    }
  }

  int _compareVersions(String left, String right) => compareAppVersions(left, right);
}

int compareAppVersions(String left, String right) {
  List<int> parts(String value) => value
      .replaceFirst(RegExp(r'^[vV]'), '')
      .split('+')
      .first
      .split('-')
      .first
      .split('.')
      .map((part) => int.tryParse(part) ?? 0)
      .toList();
  final a = parts(left);
  final b = parts(right);
  for (var i = 0; i < (a.length > b.length ? a.length : b.length); i++) {
    final x = i < a.length ? a[i] : 0;
    final y = i < b.length ? b[i] : 0;
    if (x != y) return x.compareTo(y);
  }
  return 0;
}

@pragma('vm:entry-point')
void updateCallbackDispatcher() {
  WidgetsFlutterBinding.ensureInitialized();
  Workmanager().executeTask((task, inputData) async {
    try {
      final response = await http.get(
        Uri.parse(
          'https://api.github.com/repos/maniind1593/Money-view-flutter/releases/latest',
        ),
        headers: const {
          'Accept': 'application/vnd.github+json',
          'X-GitHub-Api-Version': '2022-11-28',
        },
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) return true;

      final release = jsonDecode(response.body) as Map<String, dynamic>;
      final tag = (release['tag_name'] ?? '').toString();
      final version = tag.replaceFirst(RegExp(r'^[vV]'), '');
      final package = await PackageInfo.fromPlatform();
      if (compareAppVersions(version, package.version) <= 0) return true;

      final assets = (release['assets'] as List<dynamic>? ?? [])
          .whereType<Map<String, dynamic>>();
      final hasApk = assets.any((asset) =>
          (asset['name'] ?? '').toString().toLowerCase().endsWith('.apk') &&
          asset['browser_download_url'] is String);
      if (!hasApk) return true;

      final prefs = await SharedPreferences.getInstance();
      if (prefs.getString('last_update_notification_tag') == tag) return true;

      final notifications = FlutterLocalNotificationsPlugin();
      await notifications.initialize(
        const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      await notifications.show(
        7201,
        'Pocket Money update available',
        'Version $version is ready. Open the app to download and install.',
        const NotificationDetails(
          android: AndroidNotificationDetails(
            'app_updates',
            'App updates',
            channelDescription:
                'Notifications when a new app version is available',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
      await prefs.setString('last_update_notification_tag', tag);
      return true;
    } catch (_) {
      return false;
    }
  });
}
