import 'dart:io';
import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

import '../data/nutrition_repository.dart';
import '../models/nutrition.dart';
import '../services/food_photo_service.dart';
import '../services/meal_photo_library.dart';
import '../services/permission_prompt_service.dart';
import '../services/vietnamese_food_classifier.dart';
import '../theme/food_images.dart';

// --- Local Emerald Glassmorphism palette (aligned with Home v2.4.0) ---
const Color _kBg = Color(0xFFF1F7F4);
const Color _kMintTint = Color(0xFFEAF7F1);
const Color _kBorder = Color(0xFFE2EFE9);
const Color _kSurface = Colors.white;
const Color _kEmerald = Color(0xFF10B981);
const Color _kEmeraldDeep = Color(0xFF047857);
const Color _kTeal = Color(0xFF0D9488);
const Color _kTextPrimary = Color(0xFF0F241D);
const Color _kTextSecondary = Color(0xFF5F736B);

// Mandatory Macro colors
const Color _kProtein = Color(0xFF10B981);
const Color _kProteinTint = Color(0xFFE6F7EF);
const Color _kCarb = Color(0xFF0EA5E9);
const Color _kCarbTint = Color(0xFFE6F4FE);
const Color _kFat = Color(0xFFF59E0B);
const Color _kFatTint = Color(0xFFFEF3E2);

const LinearGradient _kEmeraldGradient = LinearGradient(
  colors: [_kEmerald, _kTeal],
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
);

List<BoxShadow> _cardShadow({double opacity = 0.05, double blur = 16}) => [
  BoxShadow(
    color: const Color(0xFF0F241D).withValues(alpha: opacity),
    blurRadius: blur,
    offset: const Offset(0, 6),
  ),
];

String _fmtNum(double v) => v % 1 == 0
    ? v.toInt().toString()
    : v.toStringAsFixed(1).replaceAll('.', ',');

typedef PhotoChoice = ({FoodItem food, String path});

class MealPhotoScreen extends StatefulWidget {
  const MealPhotoScreen({
    super.key,
    required this.nutrition,
    required this.userId,
  });
  final NutritionRepository nutrition;
  final String userId;

  @override
  State<MealPhotoScreen> createState() => _MealPhotoScreenState();
}

class _MealPhotoScreenState extends State<MealPhotoScreen> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();
  final _mobile = Platform.isAndroid || Platform.isIOS;
  String? _path;
  String? _hint;
  bool _busy = false;
  bool _searchFocused = false;
  List<String> _similar = [];
  List<DishCandidate> _predictions = const [];
  bool _modelFailed = false;
  List<MealEntry> _history = [];
  List<FoodItem> get _catalog => widget.nutrition.catalog;

  @override
  void initState() {
    super.initState();
    _searchFocus.addListener(() {
      if (mounted && _searchFocused != _searchFocus.hasFocus) {
        setState(() => _searchFocused = _searchFocus.hasFocus);
      }
    });
    _loadHistory();
  }

  Future<void> _loadHistory() async {
    final now = DateTime.now();
    try {
      final entries = await widget.nutrition.entriesInRange(
        widget.userId,
        now.subtract(const Duration(days: 90)),
        now,
      );
      if (mounted) {
        setState(
          () => _history = entries.reversed
              .where((e) => e.userId == widget.userId && e.photoPath != null)
              .take(12)
              .toList(),
        );
      }
    } catch (_) {
      /* The catalog is still available offline. */
    }
  }

  @override
  void dispose() {
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (_mobile) {
        final allowed = await PermissionPromptService.ensureExplained(
          context,
          source == ImageSource.camera
              ? AppPermissionKind.camera
              : AppPermissionKind.photos,
        );
        if (!mounted || !allowed) return;
      }
      final file = await ImagePicker().pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 85,
      );
      if (file == null || !mounted) return;
      if (await file.length() > 24 * 1024 * 1024) throw const FormatException();
      if (!mounted) return;
      setState(() {
        _path = file.path;
        _search.clear();
        _hint = null;
        _similar = [];
        _predictions = const [];
        _modelFailed = false;
      });
      FoodGuess? guess;
      var predictions = const <DishCandidate>[];
      var modelFailed = false;
      if (_mobile) {
        try {
          predictions = await VietnameseFoodClassifier.predict(file.path);
        } catch (_) {
          modelFailed = true;
        }
        if (!mounted) return;
      }
      final clear = VietnameseFoodClassifier.hasClearLead(predictions);
      if (_mobile && !clear) {
        try {
          guess = await guessFoodFromPhoto(file.path);
        } catch (_) {
          /* Use local suggestions below. */
        }
      }
      final fromName = !clear && guess == null
          ? matchFoodText(p.basenameWithoutExtension(file.name))
          : null;
      final ids = clear
          ? const <String>[]
          : await MealPhotoLibrary.similar(file.path, _history);
      if (!mounted) return;
      setState(() {
        _similar = ids;
        _predictions = predictions;
        _modelFailed = modelFailed;
        _search.text = clear
            ? predictions.first.searchTerm
            : guess?.keyword ?? fromName?.keyword ?? '';
        _hint = clear
            ? 'Chọn món đúng trong danh mục'
            : guess != null
            ? 'Gợi ý bổ sung từ ảnh'
            : fromName != null
            ? 'Gợi ý từ tên tệp'
            : null;
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Không mở được ảnh. Hãy chọn ảnh JPG hoặc PNG dưới 24 MB.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _heroPreview(String? path) {
    final hasImage = path != null;
    final height = hasImage ? 220.0 : 210.0;

    return Container(
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _kBorder),
        boxShadow: [
          BoxShadow(
            color: _kEmerald.withValues(alpha: 0.14),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (hasImage)
              Image.file(
                File(path),
                width: double.infinity,
                height: height,
                fit: BoxFit.cover,
                cacheWidth: 850,
                errorBuilder: (_, _, _) => Container(
                  color: _kMintTint,
                  alignment: Alignment.center,
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.broken_image_outlined,
                        size: 36,
                        color: _kTextSecondary,
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Không thể hiển thị ảnh.',
                        style: TextStyle(color: _kTextSecondary),
                      ),
                    ],
                  ),
                ),
              )
            else
              Image.asset(
                'assets/images/food/meal_lunch.jpg',
                height: height,
                width: double.infinity,
                fit: BoxFit.cover,
              ),
            // Subtle bottom/top gradient scrim
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    _kTextPrimary.withValues(alpha: 0.22),
                    Colors.transparent,
                    _kTextPrimary.withValues(alpha: hasImage ? 0.25 : 0.50),
                  ],
                  stops: const [0.0, 0.45, 1.0],
                ),
              ),
            ),
            // Subtle static corner viewfinder brackets (no infinite repeat)
            const Padding(
              padding: EdgeInsets.all(16),
              child: CustomPaint(painter: _ViewfinderPainter()),
            ),
            // Frosted AI Food Vision badge
            Positioned(
              top: 14,
              left: 14,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.86),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          size: 14,
                          color: _kEmeraldDeep,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          hasImage ? 'Đã nạp ảnh món' : 'AI Food Vision',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _kEmeraldDeep,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            if (!hasImage)
              const Positioned(
                left: 18,
                right: 18,
                bottom: 16,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nhận diện món ăn Việt',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.2,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Xử lý trực tiếp trên thiết bị, xem ngay calo & macro',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _analyzingCard() {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kEmerald.withValues(alpha: 0.3)),
        boxShadow: _cardShadow(opacity: 0.05, blur: 12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 17, color: _kEmerald),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Đang phân tích ảnh trên thiết bị…',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _kTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: const LinearProgressIndicator(
              minHeight: 5,
              backgroundColor: _kMintTint,
              color: _kEmerald,
            ),
          ),
        ],
      ),
    );
  }

  Widget _choices(String path) {
    final query = _search.text.trim();
    final matches = photoFoodChoices(_catalog, query);
    final similar = [
      if (query.isEmpty || _hint != null)
        for (final id in _similar)
          widget.nutrition.foodFromEntry(
            _history.firstWhere((e) => e.foodId == id),
          ),
    ];
    final foods = {
      for (final food in [...similar, ...matches]) food.id: food,
    }.values;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_busy)
          _analyzingCard()
        else ...[
          if (_predictions.isNotEmpty) ...[
            DishSuggestions(
              candidates: _predictions,
              selected: query,
              onSelected: (candidate) => setState(() {
                _search.text = candidate.searchTerm;
                _hint = null;
                _similar = [];
              }),
            ),
            const SizedBox(height: 16),
          ] else if (_modelFailed)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _kFatTint,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kFat.withValues(alpha: 0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline_rounded, size: 18, color: _kFat),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chưa chạy được mô hình món Việt. Bạn có thể chọn món bằng tên.',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: _kTextPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Row(
            children: [
              const Icon(
                Icons.restaurant_menu_rounded,
                size: 18,
                color: _kEmeraldDeep,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  _hint ??
                      (query.isNotEmpty
                          ? 'Chọn món đúng trong danh mục'
                          : similar.isNotEmpty
                          ? 'Ảnh gần giống trong nhật ký'
                          : 'Món trong ảnh là gì?'),
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: _kTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            decoration: BoxDecoration(
              color: _kSurface,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: _searchFocused ? _kEmerald : _kBorder,
                width: _searchFocused ? 1.6 : 1,
              ),
              boxShadow: _searchFocused
                  ? [
                      BoxShadow(
                        color: _kEmerald.withValues(alpha: 0.14),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : _cardShadow(opacity: 0.03, blur: 10),
            ),
            child: TextField(
              controller: _search,
              focusNode: _searchFocus,
              onChanged: (_) => setState(() => _hint = null),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w500,
                color: _kTextPrimary,
              ),
              decoration: InputDecoration(
                prefixIcon: Icon(
                  Icons.search_rounded,
                  color: _searchFocused ? _kEmerald : _kTextSecondary,
                ),
                hintText: 'Tìm hoặc sửa tên món',
                hintStyle: const TextStyle(color: _kTextSecondary),
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                suffixIcon: query.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Xóa tên món',
                        icon: const Icon(
                          Icons.close_rounded,
                          color: _kTextSecondary,
                        ),
                        onPressed: () => setState(() {
                          _search.clear();
                          _hint = null;
                        }),
                      ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          if (foods.isEmpty && query.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: _kSurface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: _kBorder),
              ),
              child: const Text(
                'Chưa tìm thấy món. Thử tên ngắn hơn.',
                style: TextStyle(color: _kTextSecondary, fontSize: 13),
              ),
            ),
          if (query.isEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final word in [
                  'Phở',
                  'Bún',
                  'Cơm',
                  'Bánh mì',
                  'Gỏi',
                  'Cháo',
                ])
                  ActionChip(
                    backgroundColor: _kSurface,
                    side: const BorderSide(color: _kBorder),
                    labelStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: _kTextPrimary,
                    ),
                    label: Text(word),
                    onPressed: () => setState(() {
                      _search.text = word;
                      _hint = null;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
          ],
          for (final food in foods.take(12))
            _MatchedFoodCard(
              food: food,
              isSimilar: _similar.contains(food.id),
              onTap: () => Navigator.pop(context, (food: food, path: path)),
            ),
          if (foods.length > 12)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: Text(
                'Nhập thêm tên món để thu hẹp kết quả.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: _kTextSecondary),
              ),
            ),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final path = _path;
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kBg,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: Tooltip(
              message: 'Quay lại',
              child: Material(
                color: _kSurface,
                shape: const CircleBorder(side: BorderSide(color: _kBorder)),
                child: InkWell(
                  onTap: () => Navigator.of(context).maybePop(),
                  customBorder: const CircleBorder(),
                  child: const SizedBox(
                    width: 38,
                    height: 38,
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      size: 17,
                      color: _kTextPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text(
          'Món ăn từ ảnh',
          style: TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
            color: _kTextPrimary,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 650),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                _heroPreview(path),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (_mobile) ...[
                      Expanded(
                        child: _ActionButton(
                          primary: true,
                          icon: Icons.camera_alt_rounded,
                          label: 'Chụp ảnh',
                          onTap: _busy ? null : () => _pick(ImageSource.camera),
                        ),
                      ),
                      const SizedBox(width: 10),
                    ],
                    Expanded(
                      child: _ActionButton(
                        primary: !_mobile,
                        icon: Icons.photo_library_rounded,
                        label: path == null ? 'Chọn ảnh' : 'Đổi ảnh',
                        onTap: _busy ? null : () => _pick(ImageSource.gallery),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (path != null)
                  _choices(path)
                else ...[
                  if (_busy) _analyzingCard(),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: _kMintTint,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: _kEmerald.withValues(alpha: 0.22),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.tips_and_updates_rounded,
                          size: 18,
                          color: _kEmeraldDeep,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _mobile
                                ? 'Chụp rõ món chính để gợi ý nhanh tên món và khẩu phần trước khi lưu.'
                                : 'Gợi ý theo ảnh bạn chọn hoặc tự tìm tên món.',
                            style: const TextStyle(
                              fontSize: 12.5,
                              height: 1.4,
                              fontWeight: FontWeight.w600,
                              color: _kTextPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),
                  if (_history.isNotEmpty) ...[
                    const Row(
                      children: [
                        Icon(
                          Icons.history_rounded,
                          size: 18,
                          color: _kEmeraldDeep,
                        ),
                        SizedBox(width: 7),
                        Text(
                          'Ảnh bữa trước',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: _kTextPrimary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final entry in _history)
                      _HistoryPhotoCard(
                        entry: entry,
                        onTap: _busy
                            ? null
                            : () => setState(() {
                                _path = entry.photoPath;
                                _search.text = entry.foodName;
                                _hint = 'Từ nhật ký';
                                _similar = [entry.foodId];
                              }),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ViewfinderPainter extends CustomPainter {
  const _ViewfinderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withValues(alpha: 0.78)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const len = 22.0;
    const r = 8.0;
    final w = size.width;
    final h = size.height;

    final path = Path()
      // Top-left
      ..moveTo(0, len)
      ..lineTo(0, r)
      ..quadraticBezierTo(0, 0, r, 0)
      ..lineTo(len, 0)
      // Top-right
      ..moveTo(w - len, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, len)
      // Bottom-left
      ..moveTo(0, h - len)
      ..lineTo(0, h - r)
      ..quadraticBezierTo(0, h, r, h)
      ..lineTo(len, h)
      // Bottom-right
      ..moveTo(w - len, h)
      ..lineTo(w - r, h)
      ..quadraticBezierTo(w, h, w, h - r)
      ..lineTo(w, h - len);

    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _ActionButton extends StatelessWidget {
  final bool primary;
  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  const _ActionButton({
    required this.primary,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(16),
      child: Ink(
        decoration: BoxDecoration(
          gradient: primary && enabled ? _kEmeraldGradient : null,
          color: primary
              ? (enabled ? null : const Color(0xFFCBD8D2))
              : _kSurface,
          borderRadius: BorderRadius.circular(16),
          border: primary ? null : Border.all(color: _kBorder, width: 1.2),
          boxShadow: primary && enabled
              ? [
                  BoxShadow(
                    color: _kEmerald.withValues(alpha: 0.28),
                    blurRadius: 12,
                    offset: const Offset(0, 5),
                  ),
                ]
              : _cardShadow(opacity: 0.04, blur: 10),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 19,
                  color: primary ? Colors.white : _kEmeraldDeep,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: primary ? Colors.white : _kEmeraldDeep,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MacroMiniChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  final Color tint;

  const _MacroMiniChip({
    required this.label,
    required this.value,
    required this.color,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label $value',
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}

class _MatchedFoodCard extends StatelessWidget {
  final FoodItem food;
  final bool isSimilar;
  final VoidCallback onTap;

  const _MatchedFoodCard({
    required this.food,
    required this.isSimilar,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isSimilar ? _kEmerald.withValues(alpha: 0.4) : _kBorder,
        ),
        boxShadow: _cardShadow(opacity: 0.04, blur: 12),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 11, 10, 11),
            child: Row(
              children: [
                FoodThumb(
                  food: food,
                  size: 54,
                  radius: 14,
                  background: _kMintTint,
                  fallback: const Icon(
                    Icons.restaurant_rounded,
                    color: _kEmerald,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isSimilar)
                        Container(
                          margin: const EdgeInsets.only(bottom: 4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: _kMintTint,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            'Ảnh tương tự',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: _kEmeraldDeep,
                            ),
                          ),
                        ),
                      Text(
                        food.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _kTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(
                              text: '${food.calories} kcal',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _kEmeraldDeep,
                              ),
                            ),
                            TextSpan(
                              text: ' · ${food.servingLabel}',
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: _kTextSecondary,
                              ),
                            ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 5,
                        runSpacing: 4,
                        children: [
                          _MacroMiniChip(
                            label: 'P',
                            value: '${_fmtNum(food.protein)}g',
                            color: _kProtein,
                            tint: _kProteinTint,
                          ),
                          _MacroMiniChip(
                            label: 'C',
                            value: '${_fmtNum(food.carbs)}g',
                            color: _kCarb,
                            tint: _kCarbTint,
                          ),
                          _MacroMiniChip(
                            label: 'F',
                            value: '${_fmtNum(food.fat)}g',
                            color: _kFat,
                            tint: _kFatTint,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _kTextSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HistoryPhotoCard extends StatelessWidget {
  final MealEntry entry;
  final VoidCallback? onTap;

  const _HistoryPhotoCard({required this.entry, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kBorder),
        boxShadow: _cardShadow(opacity: 0.04, blur: 10),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(11, 10, 10, 10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.file(
                    File(entry.photoPath!),
                    width: 56,
                    height: 56,
                    cacheWidth: 120,
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) => Container(
                      width: 56,
                      height: 56,
                      color: _kMintTint,
                      child: const Icon(
                        Icons.broken_image_outlined,
                        color: _kTextSecondary,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.foodName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _kTextPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${entry.slot.label} · ${entry.eatenAt.day}/${entry.eatenAt.month}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: _kTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: _kMintTint,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${entry.calories} kcal',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _kEmeraldDeep,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _kTextSecondary,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class DishSuggestions extends StatelessWidget {
  const DishSuggestions({
    super.key,
    required this.candidates,
    required this.selected,
    required this.onSelected,
  });

  final List<DishCandidate> candidates;
  final String selected;
  final ValueChanged<DishCandidate> onSelected;

  @override
  Widget build(BuildContext context) {
    final clear = VietnameseFoodClassifier.hasClearLead(candidates);
    final accent = clear ? _kEmeraldDeep : _kFat;
    final tint = clear ? _kMintTint : _kFatTint;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                clear ? Icons.auto_awesome_rounded : Icons.help_outline_rounded,
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  clear
                      ? 'Gợi ý món Việt'
                      : 'AI chưa chắc chắn. Bạn chọn món nhé.',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: clear ? _kTextPrimary : _kTextPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              for (final candidate in candidates)
                ChoiceChip(
                  label: Text(candidate.name),
                  selected: selected == candidate.searchTerm,
                  showCheckmark: true,
                  checkmarkColor: Colors.white,
                  selectedColor: _kEmerald,
                  backgroundColor: _kSurface,
                  side: BorderSide(
                    color: selected == candidate.searchTerm
                        ? _kEmerald
                        : _kBorder,
                  ),
                  labelStyle: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: selected == candidate.searchTerm
                        ? Colors.white
                        : _kTextPrimary,
                  ),
                  onSelected: (_) => onSelected(candidate),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
