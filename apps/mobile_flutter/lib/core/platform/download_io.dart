import 'dart:convert';

import 'package:file_picker/file_picker.dart';

import 'mobile.dart';

bool get canDownloadFiles => isNativeMobile;

/// Use the system document picker, without general storage permission.
Future<bool> downloadTextFile(String fileName, String text, {String mimeType = 'application/json'}) async =>
    await FilePicker.saveFile(fileName: fileName, bytes: utf8.encode(text), mimeType: mimeType) != null;
