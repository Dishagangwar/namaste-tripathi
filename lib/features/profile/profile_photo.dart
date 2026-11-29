import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';

/// Gets a profile picture from the camera or gallery and keeps a copy in the
/// app's own storage.
///
/// The picker hands back a path in a cache folder the system may clear, so
/// the picture is copied somewhere that lasts.
class ProfilePhotoPicker {
  const ProfilePhotoPicker();

  /// The stored path, or null if the user backed out.
  Future<String?> pick(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 800,
      maxHeight: 800,
      imageQuality: 85,
    );
    if (picked == null) return null;

    final dir = await getApplicationDocumentsDirectory();
    final dest =
        '${dir.path}/profile_${DateTime.now().millisecondsSinceEpoch}.jpg';
    await File(picked.path).copy(dest);
    return dest;
  }

  /// Deletes a stored picture. Never throws: a missing file is already gone.
  Future<void> discard(String? path) async {
    if (path == null) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
