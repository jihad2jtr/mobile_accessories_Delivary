import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/user_models.dart';

/// خدمة التحديث الداخلي للتطبيق:
/// تتحقق من رقم الإصدار، وتنزّل ملف APK في ملف مؤقت (.part) مع التحقق من اكتماله
/// وصلاحية ترويسة الحزمة (PK) قبل اعتماده وفتح شاشة التثبيت.
class AppUpdateService {
  const AppUpdateService();

  static const _channel = MethodChannel('com.masar.masar/app_updater');

  /// قفل لمنع تداخل أكثر من عملية تحميل لنفس الملف في نفس الوقت.
  static final Map<String, Future<String?>> _inFlightDownloads = {};

  /// التحقق من أن الملف يبدأ بترويسة ZIP/APK الصالحة (`PK\x03\x04`) وحجمه معقول.
  static Future<bool> _isValidApkFile(File file) async {
    try {
      if (!await file.exists()) return false;
      final len = await file.length();
      // أي ملف APK حقيقي أكبر من 1 ميجابايت
      if (len < 1024 * 1024) return false;
      final raf = await file.open(mode: FileMode.read);
      try {
        final header = await raf.read(4);
        if (header.length < 4) return false;
        return header[0] == 0x50 &&
            header[1] == 0x4B &&
            header[2] == 0x03 &&
            header[3] == 0x04;
      } finally {
        await raf.close();
      }
    } catch (_) {
      return false;
    }
  }

  Future<String> getCurrentVersion() async {
    if (kIsWeb || !Platform.isAndroid) return '1.0.0';
    try {
      final v = await _channel.invokeMethod<String>('getVersionName');
      return (v != null && v.trim().isNotEmpty) ? v.trim() : '1.0.0';
    } catch (_) {
      return '1.0.0';
    }
  }

  /// يتحقق من وجود إصدار أحدث، وإن وُجد ينزّله بالكامل ويعيد مسار الملف الجاهز للتثبيت.
  Future<String?> downloadUpdateIfAvailable(
    AppUpdateConfig config, {
    void Function(double? progress)? onProgress,
    bool force = false,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    final rawUrl = config.downloadUrl.trim();
    if (rawUrl.isEmpty) return null;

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
    final finalFile = File('${dir.path}/update_$safeVersion.apk');
    final partFile = File('${dir.path}/update_$safeVersion.apk.part');

    // إذا وُجدت نسخة مكتملة وصالحة مسبقاً نعيدها مباشرة
    if (await _isValidApkFile(finalFile)) {
      onProgress?.call(1.0);
      return finalFile.path;
    } else if (await finalFile.exists()) {
      try {
        await finalFile.delete();
      } catch (_) {}
    }

    // إذا كان هناك تحميل جارٍ لنفس الإصدار ننتظره بدلاً من بدء تحميل مكرر
    final existing = _inFlightDownloads[safeVersion];
    if (existing != null) {
      return existing;
    }

    final future = _performDownload(
      rawUrl: rawUrl,
      finalFile: finalFile,
      partFile: partFile,
      onProgress: onProgress,
    );
    _inFlightDownloads[safeVersion] = future;
    try {
      return await future;
    } finally {
      _inFlightDownloads.remove(safeVersion);
    }
  }

  Future<String?> _performDownload({
    required String rawUrl,
    required File finalFile,
    required File partFile,
    void Function(double? progress)? onProgress,
  }) async {
    if (await partFile.exists()) {
      try {
        await partFile.delete();
      } catch (_) {}
    }

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20);
    try {
      final req = await client.getUrl(Uri.parse(rawUrl));
      final res = await req.close();
      if (res.statusCode != 200) return null;

      // تجنب حفظ صفحات HTML (مثل صفحات التأكيد أو الأخطاء) كملف APK
      final contentType = res.headers.contentType?.mimeType.toLowerCase() ?? '';
      if (contentType.contains('text/html')) {
        return null;
      }

      final totalBytes = res.contentLength;
      var received = 0;
      final sink = partFile.openWrite();
      try {
        await for (final chunk in res) {
          sink.add(chunk);
          received += chunk.length;
          if (totalBytes > 0) {
            onProgress?.call((received / totalBytes).clamp(0.0, 0.99));
          } else {
            onProgress?.call(null);
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      // التحقق من اكتمال الحجم بالكامل عند معرفة contentLength
      if (totalBytes > 0 && received < totalBytes) {
        if (await partFile.exists()) await partFile.delete();
        return null;
      }

      // التحقق من أن الملف المحمّل هو APK صالح قبل نقله للاسم النهائي
      if (!await _isValidApkFile(partFile)) {
        if (await partFile.exists()) await partFile.delete();
        return null;
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      final moved = await partFile.rename(finalFile.path);
      onProgress?.call(1.0);
      return moved.path;
    } catch (_) {
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      return null;
    } finally {
      client.close();
    }
  }

  Future<bool> installApk(String filePath) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    final file = File(filePath);
    if (!await _isValidApkFile(file)) {
      if (await file.exists()) {
        try {
          await file.delete();
        } catch (_) {}
      }
      return false;
    }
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
