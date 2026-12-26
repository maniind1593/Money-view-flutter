import 'dart:io';

import 'package:path_provider/path_provider.dart';

Future<String> saveDownloadedApk(List<int> bytes) async {
  final directory = await getApplicationSupportDirectory();
  final file = File('${directory.path}/pocket-money-update.apk');
  await file.writeAsBytes(bytes, flush: true);
  return file.path;
}
