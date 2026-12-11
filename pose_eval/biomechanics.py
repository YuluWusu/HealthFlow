"""Convert PoseFrame sequences into PoseTelemetryResponse and PoseSetReportResponse JSON."""

from __future__ import annotations

from dataclasses import dataclass
import math
from typing import Any, Mapping, Optional, Sequence

from .contract import Keypoint, PoseFrame, calc_normalized_angle, extract_features_12


@dataclass(frozen=True)
class _ExerciseRule:
    exercise_id: str
    display_name: str
    title_vi: str
    is_hold_based: bool
    phases: tuple[str, ...]
    down_deg: float
    up_deg: float
    min_body_line_deg: float
    variant_label: str


_EXERCISE_RULES: dict[str, _ExerciseRule] = {
    "pushups": _ExerciseRule(
        exercise_id="ai_pose_pushup",
        display_name="PUSH-UP",
        title_vi="Phân tích kỹ thuật Hít đất (Push-up)",
        is_hold_based=False,
        phases=("up", "down", "lockout"),
        down_deg=95.0,
        up_deg=155.0,
        min_body_line_deg=150.0,
        variant_label="Chống đẩy chuẩn",
    ),
    "squat": _ExerciseRule(
        exercise_id="squat",
        display_name="SQUAT",
        title_vi="Phân tích kỹ thuật Squat",
        is_hold_based=False,
        phases=("up", "down", "lockout"),
        down_deg=105.0,
        up_deg=160.0,
        min_body_line_deg=140.0,
        variant_label="Squat tự do",
    ),
    "front_lever": _ExerciseRule(
        exercise_id="ai_pose_front_lever",
        display_name="FRONT LEVER",
        title_vi="Phân tích kỹ thuật Front Lever",
        is_hold_based=True,
        phases=("setup", "hold", "release"),
        down_deg=155.0,
        up_deg=155.0,
        min_body_line_deg=155.0,
        variant_label="Front Lever",
    ),
}


def _angle_deg(a: Optional[Keypoint], b: Optional[Keypoint], c: Optional[Keypoint]) -> Optional[float]:
    if a is None or b is None or c is None:
        return None
    if not (a.visible and b.visible and c.visible):
        return None
    return calc_normalized_angle((a.x, a.y), (b.x, b.y), (c.x, c.y)) * 180.0


def _horizon_tilt_deg(sh: Optional[Keypoint], hip: Optional[Keypoint]) -> Optional[float]:
    if sh is None or hip is None or not (sh.visible and hip.visible):
        return None
    dx = abs(hip.x - sh.x)
    dy = abs(hip.y - sh.y)
    if dx < 1e-6 and dy < 1e-6:
        return 0.0
    return math.degrees(math.atan2(dy, dx))


def _pick_side(kps: Mapping[str, Keypoint]) -> str:
    left_keys = ("left_shoulder", "left_elbow", "left_wrist", "left_hip", "left_knee", "left_ankle")
    right_keys = ("right_shoulder", "right_elbow", "right_wrist", "right_hip", "right_knee", "right_ankle")
    l_score = sum(kps[k].confidence for k in left_keys if k in kps)
    r_score = sum(kps[k].confidence for k in right_keys if k in kps)
    return "left" if l_score >= r_score else "right"


def _camel_anchor(side: str, part: str) -> str:
    return f"{side}{part[0].upper()}{part[1:]}"


def analyze_pose_sequence(
    frames: Sequence[PoseFrame],
    *,
    exercise_key: str = "pushups",
    model_name: str = "mediapipe_lite",
    session_id: str = "colab_session",
    fps_override: Optional[float] = None,
) -> tuple[list[dict[str, Any]], dict[str, Any]]:
    """Build per-frame PoseTelemetryResponse dicts and a PoseSetReportResponse dict."""
    rule = _EXERCISE_RULES.get(exercise_key, _EXERCISE_RULES["pushups"])
    is_squat = exercise_key == "squat"

    telemetry_list: list[dict[str, Any]] = []
    chart_history: list[dict[str, Any]] = []
    rep_scores: list[dict[str, Any]] = []
    completed_reps: list[dict[str, Any]] = []

    curr_rep_idx = 1
    curr_min_primary = 180.0
    curr_max_primary = 0.0
    curr_min_body = 180.0
    curr_bad_frames = 0
    curr_total_frames = 0
    curr_up_speeds: list[float] = []
    curr_peak_speed = 0.0
    consec_down = 0
    entered_down = False
    has_entered_hold = False
    hold_ms = 0.0

    prev_norm_y: Optional[float] = None
    prev_ts_ms: Optional[float] = None
    frames_valid = 0

    for i, f in enumerate(frames):
        dt_sec = 0.0 if prev_ts_ms is None else max(0.0, min(0.5, (f.timestamp_ms - prev_ts_ms) / 1000.0))
        prev_ts_ms = f.timestamp_ms
        if f.detected:
            frames_valid += 1

        kps = f.keypoints
        side = _pick_side(kps)
        sh = kps.get(f"{side}_shoulder")
        el = kps.get(f"{side}_elbow")
        wr = kps.get(f"{side}_wrist")
        hip = kps.get(f"{side}_hip")
        kn = kps.get(f"{side}_knee")
        an = kps.get(f"{side}_ankle")

        elbow_deg = _angle_deg(sh, el, wr) or 0.0
        knee_deg = _angle_deg(hip, kn, an) or 0.0
        body_deg = _angle_deg(sh, hip, an) or (_angle_deg(sh, hip, kn) or 0.0)
        tilt_deg = _horizon_tilt_deg(sh, hip) or 0.0

        primary_deg = knee_deg if is_squat else elbow_deg
        has_primary = primary_deg > 1.0

        # Normalized vertical coordinate in body-height units (uncalibrated).
        norm_y: Optional[float] = None
        if f.detected and sh is not None and (an is not None or hip is not None):
            end_pt = an if an is not None else hip
            span = math.hypot(end_pt.x - sh.x, end_pt.y - sh.y) * (1.0 if an is not None else 2.0)
            if span > 1e-3:
                ref_pt = hip if is_squat and hip is not None else sh
                norm_y = -ref_pt.y / span

        signed_vel = 0.0
        if norm_y is not None and prev_norm_y is not None and dt_sec > 1e-4:
            signed_vel = (prev_norm_y - norm_y) / dt_sec
        if norm_y is not None:
            prev_norm_y = norm_y
        speed_mag = min(6.0, abs(signed_vel))
        direction = "static" if speed_mag < 0.05 else ("rising" if signed_vel > 0 else "lowering")

        is_good = f.detected
        status_text = "Chuẩn form" if f.detected else "Không thấy người tập"

        if rule.is_hold_based:
            hold_ok = f.detected and elbow_deg > 155.0 and body_deg > rule.min_body_line_deg and tilt_deg <= 15.0
            if hold_ok:
                has_entered_hold = True
                hold_ms += dt_sec * 1000.0
                active_phase = "hold"
            else:
                active_phase = "release" if has_entered_hold else "setup"
                if f.detected:
                    is_good = False
                    status_text = "Giữ trục Vai-Hông thẳng & khuỷu > 155°"
        else:
            if f.detected and has_primary:
                curr_total_frames += 1
                curr_min_primary = min(curr_min_primary, primary_deg)
                curr_max_primary = max(curr_max_primary, primary_deg)
                if body_deg > 1.0:
                    curr_min_body = min(curr_min_body, body_deg)
                if signed_vel > 0.05:
                    curr_up_speeds.append(signed_vel)
                    curr_peak_speed = max(curr_peak_speed, signed_vel)

                if primary_deg < rule.down_deg:
                    consec_down += 1
                    if consec_down >= 2:
                        entered_down = True
                else:
                    consec_down = 0
                    if primary_deg > rule.up_deg and entered_down:
                        rep_score = _score_rep_stats(
                            curr_min_primary,
                            curr_max_primary,
                            curr_min_body,
                            curr_bad_frames,
                            curr_total_frames,
                            rule,
                        )
                        rep_scores.append({"rep_index": curr_rep_idx, "score": rep_score, "status": "completed"})
                        completed_reps.append(
                            {
                                "rep_index": curr_rep_idx,
                                "score": rep_score,
                                "min_primary": curr_min_primary,
                                "max_primary": curr_max_primary,
                                "min_body": curr_min_body,
                                "peak_speed": curr_peak_speed,
                                "avg_speed": sum(curr_up_speeds) / len(curr_up_speeds) if curr_up_speeds else 0.0,
                            }
                        )
                        curr_rep_idx += 1
                        curr_min_primary = 180.0
                        curr_max_primary = 0.0
                        curr_min_body = 180.0
                        curr_bad_frames = 0
                        curr_total_frames = 0
                        curr_up_speeds = []
                        curr_peak_speed = 0.0
                        entered_down = False

                if body_deg > 1.0 and body_deg < rule.min_body_line_deg:
                    is_good = False
                    curr_bad_frames += 1
                    status_text = f"Lệch trục thân ({round(body_deg)}°)"

            active_phase = "down" if entered_down else ("lockout" if primary_deg >= rule.up_deg else "up")

        chart_val = tilt_deg if rule.is_hold_based else (norm_y or 0.0)
        chart_history.append(
            {
                "t_s": round(f.timestamp_ms / 1000.0, 3),
                "y": round(chart_val, 3),
                "rep_index": 1 if rule.is_hold_based else curr_rep_idx,
                "speed": round(speed_mag, 2),
            }
        )
        if len(chart_history) > 90:
            chart_history.pop(0)

        live_score = (
            (92 if is_good else 68)
            if rule.is_hold_based
            else _score_rep_stats(curr_min_primary, curr_max_primary, curr_min_body, curr_bad_frames, max(1, curr_total_frames), rule)
        )
        overall_score = (
            round(sum(r["score"] for r in completed_reps) / len(completed_reps))
            if completed_reps
            else live_score
        )

        strip = list(rep_scores)
        if not rule.is_hold_based:
            strip.append({"rep_index": curr_rep_idx, "score": live_score if curr_total_frames > 0 else None, "status": "in_progress"})
        else:
            strip = [{"rep_index": 1, "score": live_score, "status": "in_progress" if active_phase == "hold" else "completed"}]

        avg_conf = (
            sum(kp.confidence for kp in kps.values()) / len(kps)
            if kps
            else 0.0
        )

        telemetry_list.append(
            {
                "schema_version": "1.0.0",
                "session_id": session_id,
                "exercise": {
                    "id": rule.exercise_id,
                    "display_name": rule.display_name,
                    "detected_variant": rule.variant_label,
                    "camera_view": f.camera_view or "side",
                    "is_hold_based": rule.is_hold_based,
                },
                "frame": {
                    "frame_index": f.frame_index,
                    "timestamp_ms": int(round(f.timestamp_ms)),
                    "fps": round(fps_override or 30.0, 1),
                    "pose_detected": f.detected,
                    "pose_confidence": round(avg_conf, 3),
                    "is_calibrated": False,
                },
                "summary": {
                    "overall_score": overall_score,
                    "current_rep_index": 1 if rule.is_hold_based else curr_rep_idx,
                    "target_reps": max(1, len(completed_reps) + (0 if rule.is_hold_based else 1)),
                    "active_phase": active_phase,
                    "phases": list(rule.phases),
                    "status_banner": {
                        "text": status_text,
                        "severity": "neutral" if not f.detected else ("good" if is_good else "warning"),
                    },
                },
                "rep_scores": strip,
                "kinematics": {
                    "primary_speed": {
                        "value": round(speed_mag, 2),
                        "unit": "bh/s",
                        "direction": direction,
                        "label": "tốc độ chuẩn hóa",
                    },
                    "chart": {
                        "title": "Góc nghiêng trục Vai-Hông (°)" if rule.is_hold_based else "Độ cao chuẩn hóa (bh)",
                        "y_unit": "°" if rule.is_hold_based else "bh",
                        "series": list(chart_history),
                    },
                },
                "rep_numbers": [
                    {
                        "key": "min_primary_deg",
                        "label": "Góc gối nhỏ nhất" if is_squat else "Độ sâu khuỷu tay",
                        "value": round(curr_min_primary, 1) if curr_min_primary < 180.0 else None,
                        "unit": "°",
                        "formatted": f"{round(curr_min_primary)}°" if curr_min_primary < 180.0 else "...",
                    },
                    {
                        "key": "peak_speed",
                        "label": "Tốc độ đỉnh",
                        "value": round(curr_peak_speed, 2) if curr_peak_speed > 0 else None,
                        "unit": "bh/s",
                        "formatted": f"{curr_peak_speed:.2f} bh/s" if curr_peak_speed > 0 else "...",
                    },
                ],
                "live_metrics": [
                    {
                        "pin_number": 1,
                        "key": "elbow_angle",
                        "label": "Khuỷu tay",
                        "value": round(elbow_deg, 1),
                        "unit": "°",
                        "formatted": f"{round(elbow_deg)}°",
                        "anchor_landmark": _camel_anchor(side, "elbow") if f.detected else None,
                        "severity": "good" if elbow_deg >= 155.0 else "neutral",
                    },
                    {
                        "pin_number": 2,
                        "key": "body_line_angle",
                        "label": "Lưng – Hông",
                        "value": round(body_deg, 1),
                        "unit": "°",
                        "formatted": f"{round(body_deg)}°",
                        "anchor_landmark": _camel_anchor(side, "hip") if f.detected else None,
                        "severity": "good" if body_deg >= rule.min_body_line_deg else "error",
                    },
                    {
                        "pin_number": 3,
                        "key": "horizon_tilt",
                        "label": "Độ nghiêng thân",
                        "value": round(tilt_deg, 1),
                        "unit": "°",
                        "formatted": f"{round(tilt_deg)}°",
                        "anchor_landmark": _camel_anchor(side, "shoulder") if f.detected else None,
                        "severity": "neutral",
                    },
                    {
                        "pin_number": 4,
                        "key": "knee_angle",
                        "label": "Khớp gối",
                        "value": round(knee_deg, 1),
                        "unit": "°",
                        "formatted": f"{round(knee_deg)}°",
                        "anchor_landmark": _camel_anchor(side, "knee") if f.detected else None,
                        "severity": "good" if knee_deg >= 155.0 else "neutral",
                    },
                ],
                "overlay_guides": {"plumb_lines": []},
                "rep_checks": [
                    {
                        "key": "depth_check",
                        "label": f"Độ sâu đạt ngưỡng (≤ {round(rule.down_deg)}°)",
                        "status": "passed" if curr_min_primary <= rule.down_deg else ("waiting" if curr_total_frames == 0 else "warning"),
                        "category": "caution",
                    },
                    {
                        "key": "spine_alignment",
                        "label": f"Lưng – Hông thẳng (≥ {round(rule.min_body_line_deg)}°)",
                        "status": "waiting" if body_deg <= 1.0 else ("passed" if body_deg >= rule.min_body_line_deg else "failed"),
                        "category": "error",
                    },
                ],
            }
        )

    set_report = _build_set_report(
        rule=rule,
        model_name=model_name,
        session_id=session_id,
        frames_total=max(1, len(frames)),
        frames_valid=frames_valid,
        completed_reps=completed_reps,
        hold_ms=hold_ms,
        fallback_score=telemetry_list[-1]["summary"]["overall_score"] if telemetry_list else 0,
    )
    return telemetry_list, set_report


def _score_rep_stats(
    min_primary: float,
    max_primary: float,
    min_body: float,
    bad_frames: int,
    total_frames: int,
    rule: _ExerciseRule,
) -> int:
    if total_frames <= 0:
        return 0
    score = 100
    if min_primary > rule.down_deg + 5.0:
        score -= 12
    if max_primary > 0 and max_primary < rule.up_deg:
        score -= 8
    if min_body < rule.min_body_line_deg:
        score -= 18
    if bad_frames > 0:
        score -= round((bad_frames / total_frames) * 20)
    return max(40, min(100, score))


def _build_set_report(
    *,
    rule: _ExerciseRule,
    model_name: str,
    session_id: str,
    frames_total: int,
    frames_valid: int,
    completed_reps: list[dict[str, Any]],
    hold_ms: float,
    fallback_score: int,
) -> dict[str, Any]:
    valid_pct = round((frames_valid * 100.0) / frames_total)
    if rule.is_hold_based:
        gauges = [{"rep_index": 1, "label": "lần 1", "score": fallback_score}]
        avg_score = fallback_score
        avg_speed = 0.0
        speed_drop = 0.0
        error_count = 0 if fallback_score >= 75 else 1
        caution_count = 0
        assessment = (
            f"Giữ tư thế trong {hold_ms / 1000.0:.1f} giây với điểm kỹ thuật {avg_score}/100."
        )
    else:
        gauges = [
            {"rep_index": r["rep_index"], "label": f"lần {r['rep_index']}", "score": r["score"]}
            for r in completed_reps
        ] or [{"rep_index": 1, "label": "lần 1", "score": fallback_score}]
        avg_score = round(sum(g["score"] for g in gauges) / len(gauges))
        speeds = [r["avg_speed"] for r in completed_reps if r["avg_speed"] > 0]
        avg_speed = round(sum(speeds) / len(speeds), 2) if speeds else 0.0
        speed_drop = 0.0
        if len(completed_reps) >= 2 and completed_reps[0]["peak_speed"] > 1e-4:
            speed_drop = round(
                ((completed_reps[0]["peak_speed"] - completed_reps[-1]["peak_speed"]) / completed_reps[0]["peak_speed"]) * 100.0,
                1,
            )
        hip_errors = sum(1 for r in completed_reps if r["min_body"] < rule.min_body_line_deg)
        shallow_reps = sum(1 for r in completed_reps if r["min_primary"] > rule.down_deg)
        error_count = 1 if hip_errors > 0 else 0
        caution_count = 1 if shallow_reps > 0 else 0
        assessment = (
            f"Phân tích {len(completed_reps)} rep hoàn chỉnh (điểm TB {avg_score}/100). "
            + (f"Có {hip_errors} rep trục thân lệch dưới {round(rule.min_body_line_deg)}°. " if hip_errors else "Trục lưng-hông ổn định. ")
            + (f"Có {shallow_reps} rep độ sâu chưa đạt ngưỡng {round(rule.down_deg)}°." if shallow_reps else "Biên độ đạt yêu cầu.")
        )

    return {
        "schema_version": "1.0.0",
        "session_id": session_id,
        "exercise_id": rule.exercise_id,
        "title": rule.title_vi,
        "subtitle": f"Model Colab: {model_name} · {frames_valid}/{frames_total} khung hình nhận diện hợp lệ ({valid_pct}%).",
        "per_rep_gauges": gauges,
        "kpis": {
            "reps_analyzed": 1 if rule.is_hold_based else len(completed_reps),
            "frames_valid": frames_valid,
            "frames_total": frames_total,
            "average_score": avg_score,
            "detected_variant_label": rule.variant_label,
            "detected_variant_note": f"chấm từ khung xương {model_name}",
            "error_count": error_count,
            "caution_count": caution_count,
            "avg_speed": avg_speed,
            "speed_unit": "bh/s",
            "speed_drop_pct": speed_drop,
            "is_calibrated": False,
        },
        "sections": {
            "assessment": assessment,
            "variant_explanation": f"Đo chu kỳ góc khớp chính ({round(rule.down_deg)}° ↔ {round(rule.up_deg)}°) và trục lưng-hông (≥ {round(rule.min_body_line_deg)}°).",
            "measurement_method": f"Colab {model_name} nhận diện {frames_valid}/{frames_total} khung hình ({valid_pct}%). Tốc độ dùng đơn vị chuẩn hóa bh/s do chưa hiệu chuẩn mét.",
        },
        "next_session_action_items": [
            {
                "priority": 1,
                "title": "Giữ trục lưng-hông thẳng suốt hiệp",
                "detail": f"Duy trì góc Vai-Hông-Cổ chân ≥ {round(rule.min_body_line_deg)}° ở mọi pha chuyển động.",
            },
            {
                "priority": 2,
                "title": f"Kiểm soát biên độ qua mốc {round(rule.down_deg)}°",
                "detail": "Hạ có kiểm soát 1,5–2 giây trước khi đẩy lên lockout.",
            },
            {
                "priority": 3,
                "title": "Đặt camera lấy trọn toàn thân",
                "detail": "Giữ khoảng cách để thấy rõ vai, hông và cổ chân nhằm giảm che khuất.",
            },
        ],
        "rag_narrative": None,
        "rag_sources": [],
    }
