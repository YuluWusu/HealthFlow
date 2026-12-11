# -*- coding: utf-8 -*-
"""Baseline: 12-feature MLP form classifier + TFLite export.

Usage (from the dataset root):
    python scripts/train_baseline.py [--view front] [--out baseline]

Evaluation is VIDEO-LEVEL: leave-one-fold-out over the `fold` column (each fold holds out
one whole video per class), so no frame of a validation video is ever seen in training.
The final model is trained on all videos and exported to <out>/front_lever_form.tflite.
"""
import argparse
import csv
import json
import os
import sys

import numpy as np
import tensorflow as tf
from sklearn.metrics import classification_report, confusion_matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pose_features import FEATURE_NAMES  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SEED = 42


def load(view):
    with open(os.path.join(ROOT, "labels.csv"), encoding="utf-8") as f:
        classes = [r["label"] for r in sorted(csv.DictReader(f), key=lambda r: int(r["label_id"]))]
    with open(os.path.join(ROOT, "metadata.csv"), encoding="utf-8") as f:
        keep = {r["video_id"] for r in csv.DictReader(f) if r["view"] == view}
    X, y, vid, fold = [], [], [], []
    with open(os.path.join(ROOT, "pose", "pose_features.csv"), encoding="utf-8") as f:
        for r in csv.DictReader(f):
            if r["video_id"] not in keep:
                continue
            X.append([float(r[c]) for c in FEATURE_NAMES])
            y.append(int(r["label_id"])); vid.append(r["video_id"]); fold.append(int(r["fold"]))
    return classes, np.array(X, np.float32), np.array(y), np.array(vid), np.array(fold)


def build_model(n_classes):
    m = tf.keras.Sequential([
        tf.keras.layers.Input(shape=(len(FEATURE_NAMES),)),
        tf.keras.layers.Dense(64, activation="relu"),
        tf.keras.layers.BatchNormalization(),
        tf.keras.layers.Dropout(0.25),
        tf.keras.layers.Dense(32, activation="relu"),
        tf.keras.layers.Dropout(0.2),
        tf.keras.layers.Dense(n_classes, activation="softmax"),
    ])
    m.compile(optimizer="adam", loss="sparse_categorical_crossentropy", metrics=["accuracy"])
    return m


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--view", default="front")
    ap.add_argument("--out", default=os.path.join(ROOT, "baseline"))
    args = ap.parse_args()
    np.random.seed(SEED); tf.random.set_seed(SEED)
    os.makedirs(args.out, exist_ok=True)

    classes, X, y, vid, fold = load(args.view)
    print(f"classes={classes}\nvideos={len(set(vid))} frames={len(X)} per-class={np.bincount(y)}")

    yt, yp, best_ep, vid_ok, vid_n = [], [], [], 0, 0
    for k in np.unique(fold):
        tr, va = fold != k, fold == k
        tf.keras.backend.clear_session()
        m = build_model(len(classes))
        h = m.fit(X[tr], y[tr], validation_data=(X[va], y[va]), epochs=50, batch_size=32,
                  verbose=0, callbacks=[tf.keras.callbacks.EarlyStopping(
                      patience=8, restore_best_weights=True)])
        best_ep.append(int(np.argmin(h.history["val_loss"])) + 1)
        p = m.predict(X[va], verbose=0).argmax(1)
        yt.append(y[va]); yp.append(p)
        print(f"fold {k}: frame acc={np.mean(p == y[va]):.3f}")
        for v in np.unique(vid[va]):
            s = vid[va] == v
            vote = np.bincount(p[s], minlength=len(classes)).argmax()
            vid_ok += int(vote == y[va][s][0]); vid_n += 1
            print(f"   {v:40s} -> {classes[vote]}")
    yt, yp = np.concatenate(yt), np.concatenate(yp)
    report = classification_report(yt, yp, target_names=classes, digits=3)
    cm = confusion_matrix(yt, yp)
    print(report, "\nconfusion matrix (rows=true, cols=pred):\n", cm)
    print(f"video-level accuracy (majority vote): {vid_ok}/{vid_n}")

    tf.keras.backend.clear_session()
    m = build_model(len(classes))
    m.fit(X, y, epochs=max(10, int(np.mean(best_ep))), batch_size=32, verbose=0)
    tfl = tf.lite.TFLiteConverter.from_keras_model(m).convert()
    with open(os.path.join(args.out, "front_lever_form.tflite"), "wb") as f:
        f.write(tfl)
    with open(os.path.join(args.out, "labels.txt"), "w", encoding="utf-8") as f:
        f.write("\n".join(classes))
    with open(os.path.join(args.out, "model_info.json"), "w", encoding="utf-8") as f:
        json.dump({"view": args.view, "classes": classes, "input_features": FEATURE_NAMES,
                   "input_shape": [1, len(FEATURE_NAMES)], "input_dtype": "float32",
                   "output": "softmax probabilities, same order as classes",
                   "cv_frame_accuracy": round(float(np.mean(yt == yp)), 4),
                   "cv_video_accuracy": f"{vid_ok}/{vid_n}",
                   "n_videos": int(len(set(vid))), "n_frames": int(len(X))}, f, indent=2)
    with open(os.path.join(args.out, "eval_report.txt"), "w", encoding="utf-8") as f:
        f.write(f"classes: {classes}\n\n{report}\nconfusion matrix (rows=true, cols=pred):\n{cm}\n"
                f"\nvideo-level accuracy (majority vote): {vid_ok}/{vid_n}\n")
    it = tf.lite.Interpreter(model_content=tfl); it.allocate_tensors()
    print(f"saved {len(tfl)/1024:.1f} KB tflite -> {args.out}")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
