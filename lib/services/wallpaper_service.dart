import 'dart:io';
import 'package:flutter/services.dart';

class WallpaperService {
  static const _channel = MethodChannel('com.vfbsilva.meme_organizer/wallpaper');

  static Future<String> setWallpaper(File file) async {
    try {
      final result = await _channel.invokeMethod('setWallpaper', {
        'path': file.path,
      });
      return result ?? 'Wallpaper definido';
    } on PlatformException catch (e) {
      throw Exception('Erro ao definir wallpaper: ${e.message}');
    }
  }
}
