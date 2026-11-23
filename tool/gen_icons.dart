import 'dart:io';
import 'dart:math' as math;

import 'package:image/image.dart' as img;

/// يولّد أيقونات تشغيل التطبيق (Android + iOS) من لوغو الجملاني.
///
/// الاستخدام:  dart run tool/gen_icons.dart
void main() {
  final root = Directory.current.path;
  final androidRes = '$root/android/app/src/main/res';
  final iosIcons = '$root/ios/Runner/Assets.xcassets/AppIcon.appiconset';

  // Android: ic_launcher.png لكل كثافة
  final android = <String, int>{
    'mipmap-mdpi': 48,
    'mipmap-hdpi': 72,
    'mipmap-xhdpi': 96,
    'mipmap-xxhdpi': 144,
    'mipmap-xxxhdpi': 192,
  };

  for (final e in android.entries) {
    final dir = Directory('$androidRes/${e.key}')..createSync(recursive: true);
    final bytes = img.encodePng(_logo(e.value));
    File('${dir.path}/ic_launcher.png').writeAsBytesSync(bytes);
    stdout.writeln('wrote ${e.key}/ic_launcher.png (${e.value}px)');
  }

  // iOS: أيقونات متعددة الأحجام
  final ios = <String, int>{
    'Icon-App-20x20@1x.png': 20,
    'Icon-App-20x20@2x.png': 40,
    'Icon-App-20x20@3x.png': 60,
    'Icon-App-29x29@1x.png': 29,
    'Icon-App-29x29@2x.png': 58,
    'Icon-App-29x29@3x.png': 87,
    'Icon-App-40x40@1x.png': 40,
    'Icon-App-40x40@2x.png': 80,
    'Icon-App-40x40@3x.png': 120,
    'Icon-App-60x60@2x.png': 120,
    'Icon-App-60x60@3x.png': 180,
    'Icon-App-76x76@1x.png': 76,
    'Icon-App-76x76@2x.png': 152,
    'Icon-App-83.5x83.5@2x.png': 167,
    'Icon-App-1024x1024@1x.png': 1024,
  };

  for (final e in ios.entries) {
    final bytes = img.encodePng(_logo(e.value));
    File('$iosIcons/${e.key}').writeAsBytesSync(bytes);
    stdout.writeln('wrote ${e.key} (${e.value}px)');
  }

  stdout.writeln('done.');
}

/// يرسم لوغو الجملاني: ثلاثة أشرطة مائلة باللون البرتقالي على خلفية بيضاء.
img.Image _logo(int size) {
  final image = img.Image(width: size, height: size);
  img.fill(image, color: img.ColorRgba8(255, 255, 255, 255));

  // الألوان البرتقالية.
  final orange = img.ColorRgba8(243, 107, 10, 255);
  final orangeLight = img.ColorRgba8(255, 154, 77, 255);

  final center = size / 2;
  final barLength = size * 0.72;
  final thickness = size * 0.16;
  final gap = size * 0.10;
  final corner = thickness / 2;

  // زاوية الميل: الأشرطة تصعد من أسفل-يسار إلى أعلى-يمين.
  final angle = math.pi / 3; // 60° من المحور الأفقي
  final cosA = math.cos(angle);
  final sinA = math.sin(angle);

  // الاتجاه العمودي على الأشرطة (لإزاحة الأشرطة الثلاثة).
  final perpX = -sinA;
  final perpY = cosA;

  for (var i = 0; i < 3; i++) {
    final offset = (i - 1) * (thickness + gap);
    final cx = center + perpX * offset;
    final cy = center + perpY * offset;
    final color = i == 1 ? orangeLight : orange;

    // أربع زوايا المستطيل المُدوَّر (الشريط).
    final hx = cosA * barLength / 2;
    final hy = sinA * barLength / 2;
    final wx = -sinA * thickness / 2;
    final wy = cosA * thickness / 2;

    final p1 = img.Point(cx - hx - wx, cy - hy - wy);
    final p2 = img.Point(cx + hx - wx, cy + hy - wy);
    final p3 = img.Point(cx + hx + wx, cy + hy + wy);
    final p4 = img.Point(cx - hx + wx, cy - hy + wy);

    img.fillPolygon(image, vertices: [p1, p2, p3, p4], color: color);

    // دوائر في الأطراف لإعطاء زوايا مستديرة.
    img.fillCircle(
        image, x: (cx - hx).round(), y: (cy - hy).round(), radius: corner.round(), color: color);
    img.fillCircle(
        image, x: (cx + hx).round(), y: (cy + hy).round(), radius: corner.round(), color: color);
  }

  return image;
}
