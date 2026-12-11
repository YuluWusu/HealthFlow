import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Nhãn ML Kit & từ khóa OCR -> từ khóa tìm trong danh mục món Việt.
const _keywords = {
  'pho': 'phở',
  'bun bo': 'bún bò',
  'bun cha': 'bún chả',
  'com tam': 'cơm tấm',
  'com suon': 'cơm sườn',
  'banh mi': 'bánh mì',
  'hu tieu': 'hủ tiếu',
  'goi cuon': 'gỏi cuốn',
  'cha gio': 'chả giò',
  'tra sua': 'trà sữa',
  'ca phe': 'cà phê',
  'coca': 'coca',
  'pepsi': 'pepsi',
  'zero': 'zero',
  'rice': 'cơm',
  'noodle': 'bún',
  'pasta': 'mì',
  'soup': 'canh',
  'salad': 'gỏi',
  'bread': 'bánh mì',
  'sandwich': 'bánh mì',
  'baguette': 'bánh mì',
  'cake': 'bánh',
  'dessert': 'chè',
  'egg': 'trứng',
  'chicken': 'gà',
  'fish': 'cá',
  'seafood': 'tôm',
  'shrimp': 'tôm',
  'pork': 'heo',
  'beef': 'bò',
  'steak': 'bò',
  'meat': 'thịt',
  'vegetable': 'rau',
  'broccoli': 'bông cải',
  'banana': 'chuối',
  'orange': 'cam',
  'apple': 'táo',
  'mango': 'xoài',
  'watermelon': 'dưa hấu',
  'strawberry': 'dâu',
  'fruit': 'trái cây',
  'coffee': 'cà phê',
  'tea': 'trà',
  'juice': 'nước',
  'milk': 'sữa',
  'yogurt': 'sữa chua',
  'oatmeal': 'yến mạch',
  'pizza': 'pizza',
  'hamburger': 'hamburger',
  'sushi': 'sushi',
};

class FoodGuess {
  const FoodGuess(this.label, this.keyword);
  final String label;
  final String keyword;
}

/// Nhận diện món từ ảnh chụp (kết hợp nhận diện hình ảnh + đọc chữ OCR trên
/// bao bì/thực đơn ngay trên thiết bị).
Future<FoodGuess?> guessFoodFromPhoto(String path) async {
  final input = InputImage.fromFilePath(path);
  final labeler = ImageLabeler(
    options: ImageLabelerOptions(confidenceThreshold: 0.4),
  );
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    // 1. Thử đọc chữ trên bao bì/nhãn món trước (VD: "Coca Zero", "Pho Bo"...).
    try {
      final ocr = await recognizer.processImage(input);
      final normalized = ocr.text.toLowerCase();
      for (final entry in _keywords.entries) {
        if (normalized.contains(entry.key)) {
          return FoodGuess(entry.key, entry.value);
        }
      }
    } catch (_) {}

    // 2. Nhận diện đối tượng món ăn từ hình ảnh.
    final labels = await labeler.processImage(input);
    labels.sort((a, b) => b.confidence.compareTo(a.confidence));
    for (final l in labels) {
      final k = _keywords[l.label.toLowerCase()];
      if (k != null) return FoodGuess(l.label, k);
    }
    return null;
  } finally {
    await labeler.close();
    await recognizer.close();
  }
}
