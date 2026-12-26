import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
      if (response.statusCode != 200) {
        throw HttpException('GitHub returned ${response.statusCode}.');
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
    error = null;
    notifyListeners();
    try {
      final response = await http.get(Uri.parse(url)).timeout(
            const Duration(minutes: 3),
          );
      if (response.statusCode != 200 || response.bodyBytes.isEmpty) {
        throw HttpException('APK download failed (${response.statusCode}).');
      }
      final directory = await getApplicationSupportDirectory();
      final file = File('${directory.path}/pocket-money-update.apk');
      await file.writeAsBytes(response.bodyBytes, flush: true);
      final result = await OpenFilex.open(
        file.path,
        type: 'application/vnd.android.package-archive',
      );
      if (result.type != ResultType.done) {
        throw Exception(result.message);
      }
    } catch (exception) {
      error = 'Could not download or open the installer: $exception';
    } finally {
      downloading = false;
      notifyListeners();
    }
  }

  int _compareVersions(String left, String right) {
    List<int> parts(String value) => value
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
}
