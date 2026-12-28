import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

Future<String?> pickAndStoreCustomAvatar() async {
  final result = await FilePicker.platform.pickFiles(
    type: FileType.custom,
    allowedExtensions: ['png', 'jpg', 'jpeg', 'svg', 'gif', 'webp'],
  );

  if (result == null || result.files.isEmpty || result.files.single.path == null) {
    return null;
  }

  final filePath = result.files.single.path!;
  final appDir = await getApplicationDocumentsDirectory();
  final customIconsDir = Directory(path.join(appDir.path, 'custom_icons'));
  if (!await customIconsDir.exists()) {
    await customIconsDir.create(recursive: true);
  }

  return storeCustomAvatar(File(filePath), customIconsDir);
}

/// Every import gets its own name. Reusing the original name would overwrite an
/// avatar already in use and keep showing the old image from the image cache.
Future<String> storeCustomAvatar(File source, Directory directory) async {
  final extension = path.extension(source.path).toLowerCase();
  final destination = path.join(
    directory.path,
    '${const Uuid().v4()}$extension',
  );
  return (await source.copy(destination)).path;
}
