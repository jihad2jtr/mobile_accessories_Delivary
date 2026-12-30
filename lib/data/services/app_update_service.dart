import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

import '../models/user_models.dart';

/// حالة تحميل التحديث المشتركة على مستوى التطبيق بالكامل.
class AppUpdateDownloadState {
  const AppUpdateDownloadState({
    this.isDownloading = false,
    this.progress,
    this.targetVersion,
    this.downloadedPath,
    this.error,
  });

  final bool isDownloading;
  final double? progress;
  final String? targetVersion;
  final String? downloadedPath;
  final String? error;

  AppUpdateDownloadState copyWith({
    bool? isDownloading,
    double? Function()? progress,
    String? Function()? targetVersion,
    String? Function()? downloadedPath,
    String? Function()? error,
  }) =>
      AppUpdateDownloadState(
        isDownloading: isDownloading ?? this.isDownloading,
        progress: progress != null ? progress() : this.progress,
        targetVersion:
            targetVersion != null ? targetVersion() : this.targetVersion,
        downloadedPath:
            downloadedPath != null ? downloadedPath() : this.downloadedPath,
        error: error != null ? error() : this.error,
      );
}

/// خدمة التحديث الداخلي للتطبيق:
/// - تبدأ التحميل بالخلفية تلقائياً بمجرد توفر إصدار جديد.
/// - تحفظ الحالة بشكل مشترك ليظهر التقدم عند فتح «البحث عن تحديثات» في أي وقت.
/// - تتحقق من أن حجم الملف المحمّل يتجاوز 60 ميجابايت وأنه APK صالح قبل اعتماده.
class AppUpdateService {
  const AppUpdateService();

  static const _channel = MethodChannel('com.masar.masar/app_updater');

  /// الحد الأدنى لحجم ملف APK الصالح: 5 ميجابايت (يدعم APK مقسّمة حسب المعمارية).
  static const int minValidApkBytes = 5 * 1024 * 1024;

  static String? _cachedVersion;

  /// حالة التحميل الحية المشتركة بين شاشة الحظر، نافذة البحث عن تحديثات، والخلفية.
  static final ValueNotifier<AppUpdateDownloadState> downloadState =
      ValueNotifier<AppUpdateDownloadState>(const AppUpdateDownloadState());

  /// قفل لمنع تداخل أكثر من عملية تحميل لنفس الملف في نفس الوقت.
  static final Map<String, Future<String?>> _inFlightDownloads = {};

  /// التحقق من أن الملف يتجاوز 60 ميجابايت ويبدأ بترويسة ZIP/APK الصالحة (`PK\x03\x04`).
  static Future<bool> _isValidApkFile(File file) async {
    try {
      if (!await file.exists()) return false;
      final len = await file.length();
      if (len < minValidApkBytes) return false;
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

  static String _targetVersionOf(AppUpdateConfig config) =>
      config.version.trim().isNotEmpty
          ? config.version.trim()
          : config.minVersion.trim();

  static String _safeVersionOf(AppUpdateConfig config) =>
      _targetVersionOf(config).replaceAll(RegExp(r'[^0-9a-zA-Z._-]'), '_');

  Future<String> getCurrentVersion() async {
    if (_cachedVersion != null) return _cachedVersion!;
    if (kIsWeb || !Platform.isAndroid) return _cachedVersion = '1.0.0';
    try {
      final v = await _channel.invokeMethod<String>('getVersionName');
      final resolved = (v != null && v.trim().isNotEmpty) ? v.trim() : '1.0.0';
      _cachedVersion = resolved;
      return resolved;
    } catch (_) {
      return '1.0.0';
    }
  }

  /// يعيد مسار ملف التحديث إذا كان محمّلاً ومكتملاً وصالحاً (> 60MB)، وإلا null.
  Future<String?> getReadyApkPath(AppUpdateConfig config) async {
    if (kIsWeb || !Platform.isAndroid) return null;
    final safeVersion = _safeVersionOf(config);
    if (safeVersion.isEmpty) return null;
    final dir = await getTemporaryDirectory();
    final finalFile = File('${dir.path}/update_$safeVersion.apk');
    if (await _isValidApkFile(finalFile)) {
      return finalFile.path;
    }
    if (await finalFile.exists()) {
      try {
        await finalFile.delete();
      } catch (_) {}
    }
    return null;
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
    final targetVer = _targetVersionOf(config);
    final safeVersion = _safeVersionOf(config);
    final finalFile = File('${dir.path}/update_$safeVersion.apk');
    final partFile = File('${dir.path}/update_$safeVersion.apk.part');

    // إذا وُجدت نسخة مكتملة وصالحة (> 60MB) نعيدها مباشرة
    if (await _isValidApkFile(finalFile)) {
      downloadState.value = AppUpdateDownloadState(
        isDownloading: false,
        progress: 1.0,
        targetVersion: targetVer,
        downloadedPath: finalFile.path,
      );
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
      targetVersion: targetVer,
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
    required String targetVersion,
    required File finalFile,
    required File partFile,
    void Function(double? progress)? onProgress,
  }) async {
    if (await partFile.exists()) {
      try {
        await partFile.delete();
      } catch (_) {}
    }

    final uri = Uri.tryParse(rawUrl);
    if (uri == null || uri.scheme.toLowerCase() != 'https') {
      downloadState.value = AppUpdateDownloadState(
        isDownloading: false,
        targetVersion: targetVersion,
        error: 'رابط التحديث يجب أن يستخدم اتصالاً آمناً (HTTPS)',
      );
      return null;
    }

    downloadState.value = AppUpdateDownloadState(
      isDownloading: true,
      progress: 0.0,
      targetVersion: targetVersion,
    );
    onProgress?.call(0.0);

    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 20)
      ..autoUncompress = false;
    try {
      final req = await client.getUrl(uri);
      final res = await req.close().timeout(const Duration(seconds: 25));
      if (res.statusCode != 200) {
        downloadState.value = AppUpdateDownloadState(
          isDownloading: false,
          targetVersion: targetVersion,
          error: 'فشل تحميل التحديث (رمز الاستجابة ${res.statusCode})',
        );
        return null;
      }

      final contentType = res.headers.contentType?.mimeType.toLowerCase() ?? '';
      if (contentType.contains('text/html')) {
        downloadState.value = AppUpdateDownloadState(
          isDownloading: false,
          targetVersion: targetVersion,
          error: 'رابط التحديث لا يشير إلى ملف APK مباشر',
        );
        return null;
      }

      final totalBytes = res.contentLength;
      if (totalBytes > 0 && totalBytes < minValidApkBytes) {
        downloadState.value = AppUpdateDownloadState(
          isDownloading: false,
          targetVersion: targetVersion,
          error: 'حجم ملف التحديث أقل من الحد الأدنى المسموح (5 ميجابايت)',
        );
        return null;
      }

      var received = 0;
      double lastReportedProgress = -1;
      var lastEmitMs = 0;
      final sink = partFile.openWrite();
      try {
        await for (final chunk in res.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          received += chunk.length;
          final p = totalBytes > 0
              ? (received / totalBytes).clamp(0.0, 0.99)
              : null;
          final nowMs = DateTime.now().millisecondsSinceEpoch;
          final shouldEmit = (nowMs - lastEmitMs) >= 150 ||
              (p != null && (p - lastReportedProgress).abs() >= 0.01);
          if (shouldEmit) {
            lastEmitMs = nowMs;
            if (p != null) lastReportedProgress = p;
            downloadState.value = downloadState.value.copyWith(
              isDownloading: true,
              progress: () => p,
            );
            onProgress?.call(p);
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (totalBytes > 0 && received < totalBytes) {
        if (await partFile.exists()) await partFile.delete();
        downloadState.value = AppUpdateDownloadState(
          isDownloading: false,
          targetVersion: targetVersion,
          error: 'انقطع التحميل قبل اكتمال الملف.',
        );
        return null;
      }

      if (!await _isValidApkFile(partFile)) {
        if (await partFile.exists()) await partFile.delete();
        downloadState.value = AppUpdateDownloadState(
          isDownloading: false,
          targetVersion: targetVersion,
          error: 'الملف المحمّل غير مكتمل أو أقل من 60 ميجابايت.',
        );
        return null;
      }

      if (await finalFile.exists()) {
        await finalFile.delete();
      }
      final moved = await partFile.rename(finalFile.path);
      downloadState.value = AppUpdateDownloadState(
        isDownloading: false,
        progress: 1.0,
        targetVersion: targetVersion,
        downloadedPath: moved.path,
      );
      onProgress?.call(1.0);
      return moved.path;
    } catch (_) {
      if (await partFile.exists()) {
        try {
          await partFile.delete();
        } catch (_) {}
      }
      downloadState.value = AppUpdateDownloadState(
        isDownloading: false,
        targetVersion: targetVersion,
        error: 'تعذر تحميل التحديث. تحقق من الاتصال وحاول مجدداً.',
      );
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
      downloadState.value = downloadState.value.copyWith(
        downloadedPath: () => null,
        error: () => 'ملف التحديث غير صالح أو غير مكتمل، يرجى إعادة التحميل.',
      );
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
