import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:liferpg/core/platform/custom_avatar_storage_io.dart';
import 'package:path/path.dart' as p;

void main() {
  test('avatars with the same file name do not overwrite each other', () async {
    final root = await Directory.systemTemp.createTemp('liferpg_avatar_');
    addTearDown(() => root.delete(recursive: true));
    final icons = await Directory(p.join(root.path, 'icons')).create();
    final source = File(p.join(root.path, 'me.PNG'));

    await source.writeAsBytes([1]);
    final first = await storeCustomAvatar(source, icons);
    await source.writeAsBytes([2, 2]);
    final second = await storeCustomAvatar(source, icons);
    // Picking the stored file itself must not truncate it.
    final third = await storeCustomAvatar(File(first), icons);

    expect({first, second, third}, hasLength(3));
    expect(p.extension(first), '.png');
    expect(await File(first).readAsBytes(), [1]);
    expect(await File(second).readAsBytes(), [2, 2]);
    expect(await File(third).readAsBytes(), [1]);
  });
}
