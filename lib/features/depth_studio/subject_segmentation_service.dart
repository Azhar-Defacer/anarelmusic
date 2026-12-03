import 'dart:io';
import 'dart:typed_data';
import 'package:google_mlkit_subject_segmentation/google_mlkit_subject_segmentation.dart';
import 'package:image/image.dart' as img;

/// On-device Subject Segmentation service using Google ML Kit.
/// Extracts the foreground character/person as a transparent PNG with smooth
/// alpha feathering so floating iPhone music cards can sit BEHIND the subject
/// while the original photo background remains completely intact!
class SubjectSegmentationService {
  SubjectSegmenter? _segmenter;

  SubjectSegmenter get _instance {
    _segmenter ??= SubjectSegmenter(
      options: SubjectSegmenterOptions(
        enableForegroundConfidenceMask: true,
        enableForegroundBitmap: false,
        enableMultipleSubjects: SubjectResultOptions(
          enableConfidenceMask: false,
          enableSubjectBitmap: false,
        ),
      ),
    );
    return _segmenter!;
  }

  Future<Uint8List?> extractSubjectCutout(File imageFile) async {
    final inputImage = InputImage.fromFile(imageFile);
    final result = await _instance.processImage(inputImage);
    final mask = result.foregroundConfidenceMask;
    if (mask == null || mask.isEmpty) return null;

    final rawBytes = await imageFile.readAsBytes();
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return null;

    // Ensure orientation is baked in so mask coordinates match image pixels
    final oriented = img.bakeOrientation(decoded);
    final w = oriented.width;
    final h = oriented.height;

    final output = img.Image(width: w, height: h, numChannels: 4);
    final totalPixels = w * h;
    final hasExactMask = mask.length == totalPixels;

    for (int y = 0; y < h; y++) {
      for (int x = 0; x < w; x++) {
        final idx = y * w + x;
        final conf = hasExactMask
            ? mask[idx]
            : mask[(idx * mask.length ~/ totalPixels).clamp(0, mask.length - 1)];

        // Soft alpha curve for clean hair & hoodie edges
        final alphaDouble = ((conf - 0.35) / 0.45).clamp(0.0, 1.0);
        final alpha = (alphaDouble * 255).round();

        if (alpha > 4) {
          final p = oriented.getPixel(x, y);
          output.setPixelRgba(
            x,
            y,
            p.r.toInt(),
            p.g.toInt(),
            p.b.toInt(),
            alpha,
          );
        } else {
          output.setPixelRgba(x, y, 0, 0, 0, 0);
        }
      }
    }

    return Uint8List.fromList(img.encodePng(output));
  }

  Future<void> dispose() async {
    await _segmenter?.close();
    _segmenter = null;
  }
}
