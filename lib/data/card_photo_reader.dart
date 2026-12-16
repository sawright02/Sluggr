import 'package:flutter/foundation.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

enum PhotoSource { camera, library }

/// Gets a photo of a card from the user and reads the text on it.
abstract interface class CardPhotoReader {
  bool get isSupported;

  /// The text in the photo, or null if the user backed out.
  Future<String?> read(PhotoSource source);
}

/// Reads text on the device, so photos are never uploaded.
class DeviceCardPhotoReader implements CardPhotoReader {
  const DeviceCardPhotoReader();

  /// ML Kit has no web version.
  @override
  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  Future<String?> read(PhotoSource source) async {
    final photo = await ImagePicker().pickImage(
      source: switch (source) {
        PhotoSource.camera => ImageSource.camera,
        PhotoSource.library => ImageSource.gallery,
      },
      // Ample for card text, and much faster than a full-size photo.
      maxWidth: 2400,
      maxHeight: 2400,
      requestFullMetadata: false,
    );
    if (photo == null) return null;
    final recognizer = TextRecognizer();
    try {
      final result = await recognizer.processImage(
        InputImage.fromFilePath(photo.path),
      );
      return result.text;
    } finally {
      await recognizer.close();
    }
  }
}
