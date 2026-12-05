import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/user_models.dart';

/// خدمة التحديث الداخلي للتطبيق:
/// تتحقق من رقم الإصدار، وتنزّل ملف APK بالخلفية بصمت، ثم تفتح شاشة التثبيت عند موافقة العميل.
class AppUpdateService {
  const AppUpdateService();

  static const _channel = MethodChannel('com.masar.masar/app_updater');

  Future<String> getCurrentVersion() async {
    if (kIsWeb || !Platform.isAndroid) return '1.0.0';
    try {
      final v = await _channel.invokeMethod<String>('getVersionName');
      return (v != null && v.trim().isNotEmpty) ? v.trim() : '1.0.0';
    } catch (_) {
      return '1.0.0';
    }
  }

  /// يتحقق من وجود إصدار أحدث، وإن وُجد ينزّله بصمت ويعيد مسار الملف المحلي الجاهز للتثبيت.
  Future<String?> downloadUpdateIfAvailable(
    AppUpdateConfig config, {
    void Function(double? progress)? onProgress,
    bool force = false,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    if (config.downloadUrl.trim().isEmpty) return null;

    final currentVersion = await getCurrentVersion();
    final needsForce = config.isForceUpdateRequired(currentVersion);
    if (!force && !needsForce && !config.isNewerThan(currentVersion)) {
      return null;
    }

    final dir = await getTemporaryDirectory();
    final targetVer = config.version.trim().isNotEmpty
        ? config.version.trim()
        : config.minVersion.trim();
    final safeVersion = targetVer.replaceAll(RegExp(r'[^0-9a-zA-Z._-]'), '_');
    final file = File('${dir.path}/update_$safeVersion.apk');

    if (await file.exists() && await file.length() > 100 * 1024) {
      onProgress?.call(1.0);
      return file.path;
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);
    try {
      final req = await client.getUrl(Uri.parse(config.downloadUrl.trim()));
      final res = await req.close();
      if (res.statusCode != 200) return null;

      final totalBytes = res.contentLength;
      var received = 0;
      final sink = file.openWrite();
      await for (final chunk in res) {
        sink.add(chunk);
        received += chunk.length;
        if (totalBytes > 0) {
          onProgress?.call((received / totalBytes).clamp(0.0, 1.0));
        } else {
          onProgress?.call(null);
        }
      }
      await sink.close();

      if (await file.exists() && await file.length() > 100 * 1024) {
        onProgress?.call(1.0);
        return file.path;
      }
      return null;
    } catch (_) {
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
      return null;
    } finally {
      client.close();
    }
  }

  Future<bool> installApk(String filePath) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('installApk', {
        'path': filePath,
      });
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }
}
