import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'dart:convert';
import 'dart:io';

import './general.dart';
import './html.dart';
import './manga.dart';
import './notifications.dart';

String host = '';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  General.innerDebug("ParentWidgetState init");
  MyHtml.init();

  runApp(_WebViewWidget());
}

class _WebViewWidget extends StatefulWidget {
  @override
  _WebViewState createState() => _WebViewState();
}

class _WebViewState extends State<_WebViewWidget> {
  late final WebViewController _controller;
  bool _hasNotificationPermission = false;

  @override
  void initState() {
    super.initState();

    late final PlatformWebViewControllerCreationParams params;
    params = const PlatformWebViewControllerCreationParams();

    final WebViewController controller =
        WebViewController.fromPlatformCreationParams(params);

    controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0x00000000))

      // Toaster
      ..addJavaScriptChannel(
        'Toaster',
        onMessageReceived: (JavaScriptMessage message) {
          _logMessage(message.message);
        },
      )

      ..addJavaScriptChannel(
        'flIsApp',
        onMessageReceived: (JavaScriptMessage data) {},
      )

      ..addJavaScriptChannel(
        'flUpdateHost',
        onMessageReceived: (JavaScriptMessage data) async {
          String host = data.message;
          if (host[host.length - 1] == "/") {
            host = host.substring(0, host.length - 1);
          }

          await MyHtml.setHostFile(host);
          await _syncTemplate();
          _renderHtml(_controller);
        },
      )

      ..addJavaScriptChannel(
        'flFetchMangaList',
        onMessageReceived: (JavaScriptMessage data) async {
          String currentHost = await MyHtml.getHost();
          General.innerDebug("JS.flFetchMangaList Setting host in webview: $currentHost");
          _controller.runJavaScript("appSetHost('$currentHost');");
          await _insertMangaList();
        },
      )

      ..addJavaScriptChannel(
        'flFetchSaves',
        onMessageReceived: (JavaScriptMessage data) async {
          _syncLastReadManga();

          Directory listDir = await Manga.getMangaDir();
          listDir.listSync().forEach((manga) async {
            String alias = manga.path.split("/").last;
            String save = await Manga.getLastReadedChapter(alias);

            if (save == "") return;

            _jsRun("appSyncLastReadedChapter", "'$alias', '$save'");
          });
        },
      )

      ..addJavaScriptChannel('flDownloadManga',
          onMessageReceived: (JavaScriptMessage data) async {
        var [alias, name, url] = data.message.split("|");
        await Manga.downloadMangaInfo(alias, name, url);
        await Manga.runScriptInsertingManga(alias, _jsRun);
      })

      ..addJavaScriptChannel('flSelectManga',
          onMessageReceived: (JavaScriptMessage data) {
        Manga.syncMangaInfo(data.message, _jsRun);
      })

      ..addJavaScriptChannel('flSynchChapterSave',
          onMessageReceived: (JavaScriptMessage data) async {
        var [name, chapter] = data.message.split('|');

        await Manga.saveLastReadedChapter(name, chapter);
        _syncLastReadManga();
      })

      ..addJavaScriptChannel('flInsertImgsFromChapter',
          onMessageReceived: (JavaScriptMessage data) async {
        var [name, chapter] = data.message.split('|');
        Manga.runScriptForInsertingImgs(name, chapter, _controller.runJavaScript);
      })

      ..addJavaScriptChannel(
        'flDownloadChapters',
        onMessageReceived: (JavaScriptMessage data) async {
          if (!_hasNotificationPermission) {
            await Notifications.requestPermission();
            _hasNotificationPermission = Notifications.isWorking;

            if (!_hasNotificationPermission) {
              _jsRun("appDownloadComplete", "");
              return;
            }
          }

          var list = data.message.split("|");
          var [alias, name, preUrl, image, strChapters] = list;
          List<String> chapters = strChapters.split(";");

          int downloadedCount = 0;
          int chaptersLen = chapters.length;

          General.innerDebug("FL.flDownloadChapters: starting downloading $alias $name $preUrl");

          String title = name;
          String description = "Downloading $chaptersLen chapters";
          String descriptionDone = "All $chaptersLen chapters downloaded";

          Notifications.sendProgress(title, description, descriptionDone, chaptersLen, () {
            return downloadedCount;
          }).then((_) {
            Manga.clearDetailsCache(alias);
            _jsRun("appDownloadComplete", "");
          });

          await Manga.downloadMangaInfo(alias, name, preUrl + image);

          for (var i=0; i < chapters.length; i++) {
            var [chapter, count] = chapters[i].split("=");

            Future<void>.delayed(const Duration(milliseconds: 100), () async {
              await Manga.insertChapter(alias, chapter, preUrl, int.parse(count));
            }).then((void _) {
              downloadedCount++;
              _jsRun("appSyncDownloadedChapter", "{ alias: '$alias', chapter: { name: '$chapter', itemsCount: $count } }");
            });
          }
        },
      )

      ..addJavaScriptChannel(
        'flDownloadChapter',
        onMessageReceived: (JavaScriptMessage data) async {
          if (!_hasNotificationPermission) {
            await Notifications.requestPermission();
            _hasNotificationPermission = Notifications.isWorking;
            if (!_hasNotificationPermission) return;
          }

          var [alias, name, preUrl, image, chapter, imagesCount] = data.message.split("|");
          int imagesLen = int.parse(imagesCount);

          if (image.substring(0, 16) != "data:file;base64") {
            await Manga.downloadMangaInfo(alias, name, preUrl + image);
          }

          String title = "$name - $chapter";
          String description = "Downloading $imagesLen images";
          String descriptionDone = "All $imagesLen images downloaded";
          int downloadedCount = 0;

          Notifications.sendProgress(title, description, descriptionDone, imagesLen, () {
            return downloadedCount;
          }).then((_) {
            _jsRun("appDownloadComplete", "");
          });

          await Manga.insertChapter(alias, chapter, preUrl, imagesLen, () {
            downloadedCount++;
          });
          await Manga.clearDetailsCache(alias);
          _jsRun("appSyncDownloadedChapter", "{ alias: '$alias', chapter: { name: '$chapter', itemsCount: $imagesLen } }");
        },
      )

      ..addJavaScriptChannel(
        'flReload',
        onMessageReceived: (JavaScriptMessage data) async {
          _renderHtml(_controller);
        },
      )

      ..addJavaScriptChannel(
        'flFullReload',
        onMessageReceived: (JavaScriptMessage data) async {
          await _syncTemplate();
          _renderHtml(_controller);
        },
      )

      ..addJavaScriptChannel(
        'flRemoveAll',
        onMessageReceived: (JavaScriptMessage data) async {
          Directory parent = await Manga.getMangaDir();
          await parent.delete(recursive: true);

          await _syncTemplate();
          _renderHtml(_controller);
        },
      )

      ..addJavaScriptChannel(
        'flClearCache',
        onMessageReceived: (JavaScriptMessage data) async {
          await _syncTemplate();
          _renderHtml(_controller);
        },
      )

      ..addJavaScriptChannel(
        'flRemoveManga',
        onMessageReceived: (JavaScriptMessage data) async {
          Directory parent = await Manga.getMangaDir();
          Directory mangaDir = Directory("${parent.path}/${data.message}");
          await mangaDir.delete(recursive: true);

          await _insertMangaList();
        },
      )

      ..setNavigationDelegate(
        NavigationDelegate(onPageFinished: (String url) async {}),
      );

    _controller = controller;

    General.innerDebug("Rendering on controller");
    _renderHtml(_controller);
  }

  _logMessage(String msg) {
    // ignore: avoid_print
    print(msg);
  }

  Future<void> _syncTemplate() async {
    await MyHtml.syncHtmlTemplate();
    host = await MyHtml.getHost();
  }

  Future<void> _renderHtml(controller) async {
    await Future.delayed(const Duration(seconds: 1));

    try {
      await Notifications.setup();
      _hasNotificationPermission = Notifications.isWorking;
    } catch (error) {
      _logMessage("Setup notifications error: $error");
    }

    String content = await MyHtml.getHtml(host);
    final String htmlBase64 = base64Encode(
      const Utf8Encoder().convert(content),
    );

    controller.loadRequest(Uri.parse("data:text/html;base64,$htmlBase64"));
  }

  Future<void> _insertMangaList() async {
    await Manga.runScriptForMangaList(_jsRun);
  }

  Future<void> _syncLastReadManga() async {
    String? alias = await Manga.getLastReadManga();
    if (alias != null) {
      _jsRun("appSetLastReadManga", "'$alias'");
    }
  }

  void _jsRun(String fn, String attrs) {
    String value = "$fn($attrs)";
    General.innerDebug("_jsRun: $value");
    _controller.runJavaScript(value);
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
