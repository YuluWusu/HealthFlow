import '../features/meal_planner/models/meal_planner_constants.dart'
    show foldVietnamese;

import 'package:google_mlkit_image_labeling/google_mlkit_image_labeling.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// Nhãn ML Kit & từ khóa OCR -> từ khóa tìm trong danh mục món Việt.
const _keywords = {
  'rice noodle soup': 'phở',
  'noodle soup': 'bún',
  'fried rice': 'cơm chiên',
  'spring roll': 'gỏi cuốn',
  'summer roll': 'gỏi cuốn',
  'sticky rice': 'xôi',
  'porridge': 'cháo',
  'congee': 'cháo',
  'rice vermicelli': 'bún',
  'noodles': 'bún',
  'dumpling': 'bánh bao',
  'tofu': 'đậu hũ',
  'hot pot': 'lẩu',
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

const _dishes = [
  'phở bò',
  'phở gà',
  'phở cuốn',
  'phở xào',
  'bún bò Huế',
  'bún riêu',
  'bún thịt nướng',
  'bún đậu',
  'bún mắm',
  'bún thang',
  'bún cá',
  'bún xào',
  'bánh canh',
  'bánh xèo',
  'bánh khọt',
  'bánh cuốn',
  'bánh bèo',
  'bánh bao',
  'bánh tráng trộn',
  'bánh tráng nướng',
  'bánh chưng',
  'bánh tét',
  'bánh bột lọc',
  'mì Quảng',
  'mì xào',
  'cao lầu',
  'miến gà',
  'miến xào',
  'miến trộn',
  'cơm gà',
  'cơm chiên',
  'cơm rang',
  'cơm cháy',
  'cơm niêu',
  'cơm gạo lứt',
  'cháo gà',
  'cháo lòng',
  'cháo cá',
  'xôi gấc',
  'xôi mặn',
  'xôi đậu',
  'nem rán',
  'nem nướng',
  'bò kho',
  'cá kho',
  'thịt kho',
  'canh chua',
  'rau muống',
  'gỏi gà',
  'lẩu Thái',
  'nước mía',
  'sữa đậu nành',
  'chè đậu',
];

String _normalize(String text) =>
    foldVietnamese(text)
        .replaceAll(RegExp(r'[\u0300-\u036f]'), '')
        .replaceAll(RegExp('[^a-z0-9]+'), ' ')
        .trim();

final _phrases = ({
  ..._keywords,
  for (final dish in _dishes) _normalize(dish): dish.toLowerCase(),
}).entries.toList()..sort((a, b) => b.key.length.compareTo(a.key.length));

FoodGuess? matchFoodText(String text) {
  final words = ' ${_normalize(text)} ';
  for (final e in _phrases) {
    if (words.contains(' ${e.key} ')) return FoodGuess(e.key, e.value);
  }
  return null;
}

FoodGuess? matchFoodLabels(Iterable<String> labels) {
  final names = labels.map(_normalize).toSet();
  if (names.contains('noodle') || names.contains('noodles')) {
    if (names.contains('beef')) {
      return const FoodGuess('Beef noodles', 'phở bò');
    }
    if (names.contains('chicken')) {
      return const FoodGuess('Chicken noodles', 'phở gà');
    }
  }
  for (final label in names) {
    final guess = matchFoodText(label);
    if (guess != null) return guess;
  }
  return null;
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
      final guess = matchFoodText(ocr.text);
      if (guess != null) return guess;
    } catch (_) {}

    // 2. Nhận diện đối tượng món ăn từ hình ảnh.
    final labels = await labeler.processImage(input);
    labels.sort((a, b) => b.confidence.compareTo(a.confidence));
    return matchFoodLabels(labels.map((l) => l.label));
  } finally {
    await labeler.close();
    await recognizer.close();
  }
}
