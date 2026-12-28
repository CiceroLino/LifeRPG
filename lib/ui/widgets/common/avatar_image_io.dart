import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_theme.dart';

Widget buildAvatarImage(
  String avatarPath, {
  required Widget Function() placeholderBuilder,
  BoxFit fit = BoxFit.cover,
}) {
  if (_isDataUri(avatarPath)) {
    return _buildDataUriAvatar(avatarPath, fit, placeholderBuilder);
  }

  if (_isLocalFilePath(avatarPath)) {
    try {
      final file = avatarPath.startsWith('file://')
          ? File(Uri.parse(avatarPath).toFilePath())
          : File(avatarPath);
      if (!file.existsSync()) return placeholderBuilder();

      if (file.path.toLowerCase().endsWith('.svg')) {
        return SvgPicture.string(
          file.readAsStringSync(),
          fit: fit,
          colorFilter: const ColorFilter.mode(
            AppTheme.textPrimary,
            BlendMode.srcIn,
          ),
          placeholderBuilder: (_) => placeholderBuilder(),
        );
      }

      return Image.file(
        file,
        fit: fit,
        errorBuilder: (_, error, stackTrace) => placeholderBuilder(),
      );
    } catch (_) {
      return placeholderBuilder();
    }
  }

  if (avatarPath.toLowerCase().endsWith('.svg')) {
    return SvgPicture.asset(
      avatarPath,
      fit: fit,
      placeholderBuilder: (_) => placeholderBuilder(),
      errorBuilder: (_, error, stackTrace) => placeholderBuilder(),
    );
  }

  return Image.asset(
    avatarPath,
    fit: fit,
    errorBuilder: (_, error, stackTrace) => placeholderBuilder(),
  );
}

bool _isLocalFilePath(String avatarPath) {
  // isAbsolute also recognises Windows drive paths.
  return avatarPath.startsWith('file://') || File(avatarPath).isAbsolute;
}

bool _isDataUri(String avatarPath) => avatarPath.startsWith('data:image/');

Widget _buildDataUriAvatar(
  String avatarPath,
  BoxFit fit,
  Widget Function() placeholderBuilder,
) {
  try {
    final commaIndex = avatarPath.indexOf(',');
    if (commaIndex == -1) return placeholderBuilder();

    final metadata = avatarPath.substring(0, commaIndex);
    final bytes = base64Decode(avatarPath.substring(commaIndex + 1));
    if (metadata.contains('image/svg+xml')) {
      return SvgPicture.memory(
        bytes,
        fit: fit,
        colorFilter: const ColorFilter.mode(
          AppTheme.textPrimary,
          BlendMode.srcIn,
        ),
        placeholderBuilder: (_) => placeholderBuilder(),
      );
    }

    return Image.memory(
      bytes,
      fit: fit,
      errorBuilder: (_, error, stackTrace) => placeholderBuilder(),
    );
  } catch (_) {
    return placeholderBuilder();
  }
}
