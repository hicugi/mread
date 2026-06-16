import 'package:http/http.dart' as http;
import 'dart:io';
import 'dart:async';

import './general.dart';

String _hostUrl = 'http://127.0.0.1:8000/';
Future<void>? _pendingGetHtml;

class MyHtml {
  static Future<void> init() async {
    try {
      _hostUrl = await getHost();
      General.innerDebug("MyHtml.init initial host $_hostUrl from cache");
    } catch (_) {
      General.innerDebug("MyHtml.init initial host $_hostUrl");
    }
  }

  static Future<File> getHostFile() async {
    return General.getFile("addr");
  }

  static Future<void> setHostFile(String host) async {
    General.innerDebug("[setHostFile] $host");

    final file = await getHostFile();
    await file.writeAsString(host);

    _hostUrl = host;
  }

  static Future<String> getHost() async {
    final file = await getHostFile();
    return await file.readAsString();
  }

  static Future<File> getHtmlFile() async {
    final main = await General.getLocaleDir();
    return File("${main.path}/index.html");
  }

  static Future<String> getHtml(String host) async {
    final fileHtml = await getHtmlFile();

    if (_pendingGetHtml != null) {
      await _pendingGetHtml;
      return await fileHtml.readAsString();
    }

    if (fileHtml.existsSync()) {
      General.innerDebug("HTML template: Reading from cache");
      return await fileHtml.readAsString();
    }

    _pendingGetHtml = syncHtmlTemplate();
    await _pendingGetHtml;
    _pendingGetHtml = null;

    return await fileHtml.readAsString();
  }

  static Future<void> htmlForSettingHost() async {
    try {
      final file = await getHtmlFile();

      await file.writeAsString('''<!DOCTYPE html><html>
        <head>
          <meta name="viewport" content="width=device-width, initial-scale=1.0" />
          <style>
            body { height: 70vh; height: 70lvh; display: grid; align-items: center; }
            form { display: grid; gap: 20px; }
            input { padding: 0 10px; width: auto; height: 42px; line-height: 42px; font-size: 24px; }
            button { font-size: 24px; height: 46px; }
          </style>
        </head>
        <body>
          <div>
            <h1>Host not found</h1>
            <form>
              <input type="url" placeholder="http://127.0.0.1" />
              <button>submit</button>
            </form>
          </div>

          <script>
            const form = document.querySelector("form");
            const input = document.querySelector("input");

            form.addEventListener("submit", (e) => {
              e.preventDefault();

              const { value } = input;

              flUpdateHost.postMessage(value);
            });
          </script>
        </body></html>''');
    } catch (error) {
      General.innerDebug("Couldn't create html for setting up host");
      General.innerDebug("Error: $error");
    }
  }

  static Future<void> syncHtmlTemplate() async {
    General.innerDebug("[syncHtmlTemplate] getting template from $_hostUrl");
    final url = _hostUrl;
    final htmlFile = await getHtmlFile();

    if (!htmlFile.existsSync()) {
      General.innerDebug("[syncHtmlTemplate] couldn't download, setting up host form");
      await htmlForSettingHost();
      return;
    }

    try {
      final response = await http.get(Uri.parse(url));

      await htmlFile.writeAsString(response.body);

      General.innerDebug("[syncHtmlTemplate] got template ${response.statusCode}");
    } catch (error) {
      General.innerDebug("[syncHtmlTemplate] couldn't download, setting up host form");
      await htmlForSettingHost();
    }
  }
}
