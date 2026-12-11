import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../models/workout.dart';
import '../utils/workout_calculator.dart';

/// Dịch vụ xuất báo cáo tập luyện chuyên nghiệp ra tệp PDF (A4 tiếng Việt
/// dùng font `BeVietnamPro`) hoặc CSV (Excel UTF-8 BOM) và chia sẻ nhanh.
class WorkoutReportService {
  WorkoutReportService._();

  static final WorkoutReportService instance = WorkoutReportService._();

  factory WorkoutReportService() => instance;

  static const String regularFontAsset =
      'assets/fonts/BeVietnamPro_400Regular.ttf';
  static const String boldFontAsset = 'assets/fonts/BeVietnamPro_700Bold.ttf';

  static const _brand = PdfColor.fromInt(0xFF1E8E5A);
  static const _headerBg = PdfColor.fromInt(0xFFE8F5EE);
  static const _ink = PdfColor.fromInt(0xFF1F2937);
  static const _muted = PdfColor.fromInt(0xFF6B7280);
  static const _line = PdfColor.fromInt(0xFFD1D5DB);

  static String _d(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

  static String _t(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

  static String _fileStamp(DateTime d) =>
      '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

  static String _csvCell(Object? v) {
    final s = '${v ?? ''}';
    if (s.contains(',') || s.contains('"') || s.contains('\n')) {
      return '"${s.replaceAll('"', '""')}"';
    }
    return s;
  }

  // ── CSV (UTF-8 BOM cho Microsoft Excel) ────────────────────────────────────

  static String buildCsv({
    required List<WorkoutLog> logs,
    required DateTime from,
    required DateTime to,
    required int weeklyDaysGoal,
  }) {
    final summary = WorkoutCalculator.summarizePeriod(
      logs,
      from: from,
      to: to,
      weeklyDaysGoal: weeklyDaysGoal,
    );
    final sorted = [...logs]
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));

    final b = StringBuffer();
    void row(List<Object?> cells) => b.writeln(cells.map(_csvCell).join(','));

    row([
      'Ngày',
      'Giờ',
      'Bài tập',
      'Nhóm cơ / Danh mục',
      'Cường độ',
      'Thời lượng (phút)',
      'Thời gian thực (giây)',
      'Số động tác',
      'Năng lượng đốt (kcal)',
      'Cảm nhận',
      'Ghi chú',
    ]);

    for (final log in sorted) {
      row([
        _d(log.completedAt),
        _t(log.completedAt),
        log.workoutName,
        log.category,
        log.intensity.label,
        log.minutes,
        log.effectiveSeconds,
        log.exercisesCompleted,
        log.caloriesBurned,
        log.feedback.label,
        log.note,
      ]);
    }

    row([]);
    row([
      'TỔNG KẾT KỲ (${_d(summary.from)} - ${_d(summary.to)})',
      '',
      '${summary.totalSessions} buổi (${summary.activeDays} ngày tập)',
      '',
      '',
      summary.totalMinutes,
      '',
      '',
      summary.totalCalories,
      '',
      'Mục tiêu tuần: $weeklyDaysGoal ngày',
    ]);

    return b.toString();
  }

  Future<File> writeCsv({
    required List<WorkoutLog> logs,
    required DateTime from,
    required DateTime to,
    required int weeklyDaysGoal,
  }) async {
    final content = buildCsv(
      logs: logs,
      from: from,
      to: to,
      weeklyDaysGoal: weeklyDaysGoal,
    );
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/HealthFlow_tap_luyen_${_fileStamp(from)}_${_fileStamp(to)}.csv',
    );
    // Thêm UTF-8 BOM (EF BB BF) để Excel mở tiếng Việt không bị lỗi font.
    final bytes = <int>[0xEF, 0xBB, 0xBF, ...utf8.encode(content)];
    await file.writeAsBytes(bytes);
    return file;
  }

  // ── PDF A4 (nhúng font BeVietnamPro) ───────────────────────────────────────

  static Future<Uint8List> buildPdfBytes({
    required List<WorkoutLog> logs,
    required DateTime from,
    required DateTime to,
    required String userName,
    required int weeklyDaysGoal,
    required int currentStreak,
    required int bestStreak,
    ByteData? regularFont,
    ByteData? boldFont,
  }) async {
    final reg = regularFont ?? await rootBundle.load(regularFontAsset);
    final bld = boldFont ?? await rootBundle.load(boldFontAsset);

    final theme = pw.ThemeData.withFont(
      base: pw.Font.ttf(reg),
      bold: pw.Font.ttf(bld),
    );

    final summary = WorkoutCalculator.summarizePeriod(
      logs,
      from: from,
      to: to,
      weeklyDaysGoal: weeklyDaysGoal,
    );
    final sorted = [...logs]
      ..sort((a, b) => b.completedAt.compareTo(a.completedAt));
    final generatedAt = DateTime.now();

    final doc = pw.Document(
      title: 'Báo cáo Tập luyện HealthFlow (${_d(from)} - ${_d(to)})',
      author: 'HealthFlow',
      theme: theme,
    );

    doc.addPage(
      pw.MultiPage(
        pageTheme: pw.PageTheme(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.fromLTRB(32, 32, 32, 36),
          theme: theme,
        ),
        footer: (ctx) => pw.Container(
          padding: const pw.EdgeInsets.only(top: 6),
          decoration: const pw.BoxDecoration(
            border: pw.Border(top: pw.BorderSide(color: _line, width: 0.5)),
          ),
          child: pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Tạo bởi HealthFlow lúc ${_d(generatedAt)} ${_t(generatedAt)}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
              pw.Text(
                'Trang ${ctx.pageNumber}/${ctx.pagesCount}',
                style: const pw.TextStyle(fontSize: 8, color: _muted),
              ),
            ],
          ),
        ),
        build: (_) => [
          pw.Text(
            'BÁO CÁO TIẾN ĐỘ TẬP LUYỆN',
            style: pw.TextStyle(
              fontSize: 20,
              fontWeight: pw.FontWeight.bold,
              color: _brand,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Kỳ báo cáo: ${_d(summary.from)} – ${_d(summary.to)}',
            style: pw.TextStyle(
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            decoration: pw.BoxDecoration(
              color: _headerBg,
              borderRadius: pw.BorderRadius.circular(8),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                _kpiBox('Người tập', userName.isEmpty ? 'Người dùng' : userName),
                _kpiBox('Số buổi tập', '${summary.totalSessions} buổi'),
                _kpiBox('Tổng thời gian', '${summary.totalMinutes} phút'),
                _kpiBox('Năng lượng đốt', '${summary.totalCalories} kcal'),
                _kpiBox('Chuỗi ngày / Kỷ lục', '$currentStreak / $bestStreak ngày'),
              ],
            ),
          ),
          pw.SizedBox(height: 18),
          _sectionHeader('1. Phân bổ theo nhóm cơ & loại hình vận động'),
          pw.SizedBox(height: 6),
          if (summary.muscleBreakdown.isEmpty)
            pw.Text(
              'Chưa có dữ liệu nhóm cơ trong kỳ này.',
              style: const pw.TextStyle(fontSize: 10, color: _muted),
            )
          else
            pw.TableHelper.fromTextArray(
              border: pw.TableBorder.all(color: _line, width: 0.5),
              headerDecoration: const pw.BoxDecoration(color: _headerBg),
              headerStyle: pw.TextStyle(
                fontSize: 9.5,
                fontWeight: pw.FontWeight.bold,
                color: _ink,
              ),
              cellStyle: const pw.TextStyle(fontSize: 9.5, color: _ink),
              headers: const [
                'Nhóm cơ / Danh mục',
                'Số buổi',
                'Tổng phút',
                'Kcal tiêu hao',
                'Tỷ trọng',
              ],
              data: [
                for (final m in summary.muscleBreakdown)
                  [
                    m.category,
                    '${m.sessions}',
                    '${m.minutes} phút',
                    '${m.calories} kcal',
                    '${(m.ratio * 100).round()}%',
                  ],
              ],
            ),
          pw.SizedBox(height: 16),
          _sectionHeader('2. Nhận xét & Gợi ý huấn luyện'),
          pw.SizedBox(height: 6),
          for (final insight in summary.insights)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 6),
              child: pw.RichText(
                text: pw.TextSpan(
                  children: [
                    pw.TextSpan(
                      text: '• ${insight.title}: ',
                      style: pw.TextStyle(
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                        color: _ink,
                      ),
                    ),
                    pw.TextSpan(
                      text: insight.message,
                      style: const pw.TextStyle(fontSize: 10, color: _ink),
                    ),
                  ],
                ),
              ),
            ),
          pw.SizedBox(height: 16),
          _sectionHeader('3. Nhật ký chi tiết các buổi tập (${sorted.length} buổi)'),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            border: pw.TableBorder.all(color: _line, width: 0.5),
            headerDecoration: const pw.BoxDecoration(color: _headerBg),
            headerStyle: pw.TextStyle(
              fontSize: 9,
              fontWeight: pw.FontWeight.bold,
              color: _ink,
            ),
            cellStyle: const pw.TextStyle(fontSize: 8.8, color: _ink),
            headers: const [
              'Thời gian',
              'Bài tập',
              'Nhóm cơ',
              'Cường độ',
              'Phút',
              'Kcal',
              'Đánh giá',
            ],
            data: [
              for (final log in sorted)
                [
                  '${_d(log.completedAt)} ${_t(log.completedAt)}',
                  log.workoutName,
                  log.category,
                  log.intensity.label,
                  '${log.minutes}',
                  '${log.caloriesBurned}',
                  log.feedback == WorkoutFeedback.none
                      ? '-'
                      : log.feedback.label,
                ],
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            'Ghi chú: Lượng năng lượng đốt cháy được tính theo chỉ số MET (ACSM) kết hợp cân nặng và thời lượng vận động thực tế.',
            style: const pw.TextStyle(fontSize: 8, color: _muted),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _kpiBox(String label, String value) {
    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: [
        pw.Text(label, style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
        pw.SizedBox(height: 2),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10.5,
            fontWeight: pw.FontWeight.bold,
            color: _ink,
          ),
        ),
      ],
    );
  }

  static pw.Widget _sectionHeader(String title) {
    return pw.Text(
      title,
      style: pw.TextStyle(
        fontSize: 12.5,
        fontWeight: pw.FontWeight.bold,
        color: _brand,
      ),
    );
  }

  Future<File> writePdf({
    required List<WorkoutLog> logs,
    required DateTime from,
    required DateTime to,
    required String userName,
    required int weeklyDaysGoal,
    required int currentStreak,
    required int bestStreak,
  }) async {
    final bytes = await buildPdfBytes(
      logs: logs,
      from: from,
      to: to,
      userName: userName,
      weeklyDaysGoal: weeklyDaysGoal,
      currentStreak: currentStreak,
      bestStreak: bestStreak,
    );
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/HealthFlow_tap_luyen_${_fileStamp(from)}_${_fileStamp(to)}.pdf',
    );
    await file.writeAsBytes(bytes);
    return file;
  }

  Future<void> shareFile(File file, {String? subject}) async {
    final isPdf = file.path.toLowerCase().endsWith('.pdf');
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(file.path, mimeType: isPdf ? 'application/pdf' : 'text/csv'),
        ],
        subject: subject ?? 'Báo cáo tập luyện HealthFlow',
      ),
    );
  }

  Future<void> shareCompletedSummary({
    required String workoutName,
    required int exercisesCount,
    required String durationText,
    required int calories,
    required int streakDays,
  }) async {
    final streakPart =
        streakDays > 1 ? '\n🔥 Chuỗi ngày tập liên tiếp: $streakDays ngày!' : '';
    final text = '💪 Vừa hoàn thành bài tập "$workoutName" trên HealthFlow!\n'
        '⏱️ Thời gian: $durationText · 🏋️ $exercisesCount động tác · ⚡ $calories kcal đã đốt!$streakPart';
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'Thành tích tập luyện HealthFlow',
      ),
    );
  }
}
