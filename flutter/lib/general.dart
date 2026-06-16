import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:http/http.dart' as http;

import 'dart:io';
import 'dart:convert';
import 'dart:math';

class General {
  static void innerDebug(String value) {
    debugPrint("===================== $value");
  }

  static Future<String> getImageBase64(String path) async {
    final imageFile = File(path);

    if (!imageFile.existsSync()) {
      return "";
    }

    final imageBytes = await imageFile.readAsBytes();
    final imageBase64 = base64Encode(imageBytes);
    final stat = imageFile.statSync();

    return "data:${stat.type};base64, $imageBase64";
  }

  static Future<Directory> getLocaleDir() async {
    return await getApplicationDocumentsDirectory();
  }

  static Future<Directory> createDir(String path) async {
    final local = await getLocaleDir();
    final dir = Directory("${local.path}/$path");

    if (!dir.existsSync()) {
      dir.createSync(recursive: true);
    }

    return dir;
  }

  static Future<File> getFile(String path) async {
    final local = await getLocaleDir();
    return File("${local.path}/$path");
  }

  static Future<String?> readFile(String path) async {
    final local = await getLocaleDir();
    final file = File("${local.path}/$path");

    if (!file.existsSync()) return null;

    return await file.readAsString();
  }

  static Future<void> writeFile(String path, String content) async {
    final local = await getLocaleDir();
    final file = File("${local.path}/$path");

    await file.writeAsString(content);
  }

  static Future<void> removeFile(String path) async {
    final local = await getLocaleDir();
    final file = File("${local.path}/$path");

    if (file.existsSync()) {
      await file.delete();
    }
  }

  static List<Map<String, dynamic>> getDirSortedItems(List<FileSystemEntity> dirItems) {
    final result = dirItems.map((v) {
      final alias = v.path.split("/").last;

      var n = 0.0;
      var i = 0;

      final rgx = RegExp(r'(\d+)');
      rgx.allMatches(alias).forEach((g) {
        final s = g.group(0);
        n = n + (double.parse(s!) * pow(0.0001, i));
        i += 1;
      });

      return <String, dynamic>{
        'dir': v,
        'alias': alias,
        'n': n,
      };
    }).toList();

    result.sort((a, b) => a['n'].compareTo(b['n']));
    return result;
  }

  static Future<bool> downloadImage(String url, String filePath) async {
    final file = File(filePath);

    try {
      final response = await http.get(Uri.parse(url));

      if (file.existsSync() && file.lengthSync() == response.bodyBytes.length) {
        innerDebug("File already exists: $filePath ${response.bodyBytes.length}");
        return true;
      }

      await file.writeAsBytes(response.bodyBytes);

      const key = "app_flutter";
      final logPath = filePath.substring(filePath.indexOf(key) + key.length + 1);
      innerDebug("Downloaded image: $logPath ${response.bodyBytes.length} from $url");

      return true;
    } catch (e) {
      innerDebug("Failed to download image: $url - $e");
      return false;
    }
  }
}
