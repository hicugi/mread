import 'dart:io';

import './general.dart';

const String mangaDirName = "manga";
const String mangaInfoSuffix = "-meta";
const String mangaCoverSuffix = "-cover.jpg";
const String mangaSaveSuffix = "-save";
const String mangaInfoCacheSuffix = "-cache";
const String mangaDetailsCacheSuffix = "-cache-details";

class Manga {
  static Future<Directory> getMangaDir() async {
    final main = await General.getLocaleDir();
    final result = Directory("${main.path}/$mangaDirName");

    if (!await result.exists()) {
      result.createSync(recursive: true);
    }

    return result;
  }

  static Future<Map<String, dynamic>?> getMangaInfo(String alias) async {
    final mangaDir = await getMangaDir();
    final manga = Directory("${mangaDir.path}/$alias");

    if (!manga.existsSync()) return null;

    final name = await General.readFile("manga/$alias/$mangaInfoSuffix");
    if (name == null) return null;

    final image = await General.getImageBase64("${manga.path}/$mangaCoverSuffix");
    final currentChapter = await Manga.getLastReadedChapter(alias);

    return {
      "mangaDir": manga,
      "name": name,
      "image": image,
      "currentChapter": currentChapter,
    };
  }

  static Future<void> syncMangaInfo(
    String alias,
    void Function(String, String) jsRun,
  ) async {
    final info = await getMangaInfo(alias);

    if (info == null) {
      General.innerDebug("Manga.syncMangaInfo: $alias not found in device");
      return;
    }

    const fnName = "appSyncMangaInfo";
    final cacheFilePath = "$mangaDirName/$alias/$mangaDetailsCacheSuffix";

    final cacheContent = await General.readFile(cacheFilePath);
    if (cacheContent != null) {
      jsRun(fnName, cacheContent);
      return;
    }

    final chapters = General.getDirSortedItems(
      (info['mangaDir'] as Directory).listSync().whereType<Directory>().toList(),
    );

    final jsData = <String>[];

    for (var i = 0; i < chapters.length; i++) {
      final chapter = chapters[i];
      final chapterName = chapter['alias'] as String;
      final chapterInfo = await Manga.getChapterDetails(alias, chapterName);

      jsData.add("{ name: '$chapterName', itemsCount: ${chapterInfo['count']}, isDownloaded: true }");
    }

    final content =
        "{ alias: '$alias', name: '${info['name']}', currentChapter: '${info['currentChapter']}', chapters: [ ${jsData.join(',')} ], image: '${info['image']}' }";

    await General.writeFile(cacheFilePath, content);
    jsRun(fnName, content);
  }

  static Future<void> clearDetailsCache(String alias) async {
    await General.removeFile("$mangaDirName/$alias/$mangaDetailsCacheSuffix");
  }

  static Future<String?> getLastReadManga() async {
    final mangaDir = await getMangaDir();
    final saveFile = File("${mangaDir.path}/$mangaSaveSuffix");

    if (saveFile.existsSync()) {
      return await saveFile.readAsString();
    }

    return null;
  }

  static Future<String> getLastReadedChapter(String alias) async {
    final mangaDir = await getMangaDir();
    final saveFile = File("${mangaDir.path}/$alias/$mangaSaveSuffix");

    if (saveFile.existsSync()) {
      return await saveFile.readAsString();
    }

    return "";
  }

  static Future<void> saveLastReadedChapter(String alias, String chapter) async {
    final mangaDir = await getMangaDir();
    final mangaPath = Directory("${mangaDir.path}/$alias");

    if (!mangaPath.existsSync()) {
      mangaPath.createSync(recursive: true);
    }

    final saveFile = File("${mangaPath.path}/$mangaSaveSuffix");

    if (!saveFile.existsSync()) {
      await saveFile.create();
    }

    await saveFile.writeAsString(chapter);
    General.innerDebug("Last readed chapter saved $chapter");

    final lastReadManga = File("${mangaDir.path}/$mangaSaveSuffix");
    if (!lastReadManga.existsSync()) {
      await lastReadManga.create();
    }

    await lastReadManga.writeAsString(alias);
  }

  static Future<Map<String, dynamic>> getChapterDetails(
    String name,
    String chapter,
  ) async {
    final mangaDir = await getMangaDir();
    final path = "${mangaDir.path}/$name/$chapter";
    final chapterDir = Directory(path);

    final count = chapterDir.listSync().length;

    return {
      'path': path,
      'count': count,
    };
  }

  static Future<void> downloadMangaInfo(
    String alias,
    String name,
    String url,
  ) async {
    final mangaDir = await getMangaDir();

    General.innerDebug("$alias $name $url ${mangaDir.path}");

    final manga = Directory("${mangaDir.path}/$alias");
    if (!manga.existsSync()) {
      manga.createSync(recursive: true);
    }

    final nameFile = File("${manga.path}/$mangaInfoSuffix");
    await nameFile.writeAsString(name);

    final imageFile = File("${manga.path}/$mangaCoverSuffix");
    if (!imageFile.existsSync()) {
      await General.downloadImage(url, "${manga.path}/$mangaCoverSuffix");
    }
  }

  static Future<void> runScriptForMangaList(
    void Function(String, String) jsRun,
  ) async {
    final mangaDir = await getMangaDir();

    jsRun("appClearMangaList", "");

    final chapters = General.getDirSortedItems(
      mangaDir.listSync().whereType<Directory>().toList(),
    ).forEach((manga) async {
      final alias = manga['alias'];
      await runScriptInsertingManga(alias, jsRun);
    });
  }

  static Future<void> runScriptInsertingManga(
    String alias,
    void Function(String, String) jsRun,
  ) async {
    final cacheFilePath = "$mangaDirName/$alias/$mangaInfoCacheSuffix";

    final cacheContent = await General.readFile(cacheFilePath);
    if (cacheContent != null) {
      jsRun("appInsertManga", cacheContent);
      return;
    }

    final info = await getMangaInfo(alias);
    if (info == null) return;

    var lastChapter = "null";
    final chapters = General.getDirSortedItems(
      (info['mangaDir'] as Directory).listSync().whereType<Directory>().toList(),
    );

    if (chapters.length > 0) {
      lastChapter = chapters.last['alias'];
    }

    final content =
        "{ alias: '$alias', name: '${info['name']}', currentChapter: '${info['currentChapter']}', lastChapter: $lastChapter, image: `${info['image']}` }";

    await General.writeFile(cacheFilePath, content);
    jsRun("appInsertManga", content);
  }

  static Future<void> insertChapter(
    String alias,
    String chapter,
    String url,
    int imagesCount, [
    void Function()? callback,
  ]) async {
    final dir = await General.createDir("$mangaDirName/$alias/$chapter");

    for (var i = 0; i < imagesCount; i++) {
      final idx = i + 1;
      await General.downloadImage("${url}manga/$alias/$chapter/$i", "${dir.path}/$idx");

      callback?.call();
    }
  }

  static Future<void> runScriptForInsertingImgs(
    String alias,
    String chapter,
    void Function(String) callback,
  ) async {
    final mangaDir = await Manga.getMangaDir();
    final chapterDir = Directory("${mangaDir.path}/$alias/$chapter");

    final items = General.getDirSortedItems(
      chapterDir
          .listSync()
          .where((e) => e.path.split('/').last != 'done')
          .toList(),
    );

    for (var i = 0; i < items.length; i++) {
      final item = items[i];
      final image = item['dir'] as FileSystemEntity;

      final imageBase64 = await General.getImageBase64(image.path);

      callback("appInsertImage('$alias', '$chapter', '$imageBase64')");
    }
  }
}
