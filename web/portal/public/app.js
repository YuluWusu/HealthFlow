(() => {
  "use strict";

  const config = window.HEALTHFLOW_PORTAL_CONFIG || {};
  let allExercises = [];

  function el(tag, attrs = {}, children = []) {
    const node = document.createElement(tag);
    for (const [key, value] of Object.entries(attrs)) {
      if (value === null || value === undefined) continue;
      if (key === "class") {
        node.className = value;
      } else if (key === "text") {
        node.textContent = String(value);
      } else if (key.startsWith("on") && typeof value === "function") {
        node.addEventListener(key.slice(2), value);
      } else {
        node.setAttribute(key, String(value));
      }
    }
    for (const child of children) {
      if (child === null || child === undefined) continue;
      node.appendChild(typeof child === "string" ? document.createTextNode(child) : child);
    }
    return node;
  }

  function svgEl(tag, attrs = {}) {
    const node = document.createElementNS("http://www.w3.org/2000/svg", tag);
    for (const [key, value] of Object.entries(attrs)) {
      node.setAttribute(key, String(value));
    }
    return node;
  }

  function initThemeToggle() {
    const btn = document.getElementById("themeToggle");
    const root = document.documentElement;
    if (!btn) return;
    btn.addEventListener("click", () => {
      const next = root.getAttribute("data-bs-theme") === "dark" ? "light" : "dark";
      root.setAttribute("data-bs-theme", next);
      btn.textContent = next === "dark" ? "Sáng" : "Tối";
    });
  }

  function initDownloadAndQr() {
    const version = config.appVersion || "N/A";
    document.getElementById("heroVersion").textContent = version;
    document.getElementById("apkVersion").textContent = version;

    const repoLink = document.getElementById("repoLink");
    if (config.repositoryUrl && repoLink) {
      repoLink.href = config.repositoryUrl;
    }

    const apkBtn = document.getElementById("apkDownloadBtn");
    const apkBadge = document.getElementById("apkStatusBadge");
    const checksumWrap = document.getElementById("apkChecksumWrap");
    const checksumEl = document.getElementById("apkChecksum");

    if (typeof config.apkDownloadUrl === "string" && config.apkDownloadUrl.startsWith("https://")) {
      apkBtn.href = config.apkDownloadUrl;
      apkBtn.classList.remove("disabled");
      apkBtn.removeAttribute("aria-disabled");
      apkBtn.removeAttribute("tabindex");
      apkBtn.textContent = `Tải HealthFlow APK v${version}`;
      apkBadge.className = "badge text-bg-success mb-2";
      apkBadge.textContent = "Đã xác minh bản phát hành";
      if (config.apkSha256) {
        checksumEl.textContent = config.apkSha256;
        checksumWrap.hidden = false;
      }
    }

    const qrBox = document.getElementById("qrBox");
    if (config.qrImagePath && config.portalUrl && config.portalUrl.startsWith("https://")) {
      qrBox.className = "my-3";
      qrBox.replaceChildren(
        el("img", {
          src: config.qrImagePath,
          alt: `QR code tới ${config.portalUrl}`,
          class: "hf-qr-image",
        }),
        el("div", { class: "small mt-2", text: config.portalUrl }),
      );
    }
  }

  function difficultyBadgeClass(diff) {
    if (diff === "beginner") return "text-bg-success-subtle text-success-emphasis border border-success-subtle";
    if (diff === "advanced") return "text-bg-danger-subtle text-danger-emphasis border border-danger-subtle";
    return "text-bg-warning-subtle text-warning-emphasis border border-warning-subtle";
  }

  function openExerciseModal(exercise) {
    const title = document.getElementById("exerciseModalTitle");
    const subtitle = document.getElementById("exerciseModalSubtitle");
    const body = document.getElementById("exerciseModalBody");
    title.textContent = exercise.name;
    subtitle.textContent = `${exercise.englishName || ""} · ${exercise.muscleGroup} · ${exercise.difficultyLabel}`.replace(/^\s*·\s*/, "");

    const content = [
      el("div", { class: "row g-3 mb-3 align-items-center" }, [
        el("div", { class: "col-sm-4 text-center" }, [
          el("img", {
            src: `./${exercise.image}`,
            alt: exercise.name,
            class: "img-fluid rounded border p-2 bg-body-tertiary",
            style: "max-height:160px;object-fit:contain;",
          }),
        ]),
        el("div", { class: "col-sm-8" }, [
          el("p", { class: "mb-1" }, [el("strong", { text: "Số lần / thời lượng gợi ý: " }), exercise.defaultReps || "—"]),
          el("p", { class: "mb-1" }, [el("strong", { text: "MET ước tính: " }), String(exercise.met || "—")]),
          el("p", { class: "mb-1" }, [
            el("strong", { text: "Nhóm cơ phụ: " }),
            (exercise.secondaryMuscles || []).join(", ") || "—",
          ]),
          el("p", { class: "mb-0" }, [el("strong", { text: "Hít thở: " }), exercise.breathingTip || "—"]),
        ]),
      ]),
    ];

    if ((exercise.steps || []).length > 0) {
      content.push(el("h6", { class: "fw-bold mt-3", text: "Các bước thực hiện" }));
      content.push(
        el(
          "ol",
          { class: "mb-3" },
          exercise.steps.map((step) => el("li", { class: "mb-1", text: step })),
        ),
      );
    }

    if (exercise.commonMistake) {
      content.push(
        el("div", { class: "alert alert-warning-subtle border border-warning-subtle small mb-0" }, [
          el("strong", { text: "Lỗi thường gặp: " }),
          exercise.commonMistake,
        ]),
      );
    }

    body.replaceChildren(...content);
    const modal = bootstrap.Modal.getOrCreateInstance(document.getElementById("exerciseModal"));
    modal.show();
  }

  function renderExercises(list) {
    const grid = document.getElementById("exerciseGrid");
    const count = document.getElementById("catalogCount");
    count.textContent = `Hiển thị ${list.length} / ${allExercises.length} bài tập`;

    if (list.length === 0) {
      grid.replaceChildren(
        el("div", { class: "col-12" }, [
          el("div", { class: "hf-empty-state text-center text-body-secondary", text: "Không tìm thấy bài tập khớp bộ lọc hiện tại." }),
        ]),
      );
      return;
    }

    const cards = list.map((ex) =>
      el("div", { class: "col-sm-6 col-lg-4 col-xl-3" }, [
        el(
          "article",
          {
            class: "card h-100 border-0 shadow-sm hf-exercise-card",
            role: "button",
            tabindex: "0",
            onclick: () => openExerciseModal(ex),
            onkeydown: (e) => {
              if (e.key === "Enter" || e.key === " ") {
                e.preventDefault();
                openExerciseModal(ex);
              }
            },
          },
          [
            el("img", {
              src: `./${ex.image}`,
              alt: ex.name,
              class: "card-img-top hf-exercise-thumb",
              loading: "lazy",
            }),
            el("div", { class: "card-body d-flex flex-column" }, [
              el("div", { class: "d-flex justify-content-between align-items-start gap-2 mb-2" }, [
                el("span", { class: "badge text-bg-light border text-body-secondary", text: ex.muscleGroup }),
                el("span", { class: `badge ${difficultyBadgeClass(ex.difficulty)}`, text: ex.difficultyLabel }),
              ]),
              el("h3", { class: "h6 fw-bold mb-1", text: ex.name }),
              el("div", { class: "small text-body-secondary mb-2", text: ex.englishName || "" }),
              el("div", { class: "mt-auto d-flex justify-content-between small text-body-secondary pt-2 border-top" }, [
                el("span", { text: ex.defaultReps || "—" }),
                el("span", { text: ex.met ? `MET ${ex.met}` : "" }),
              ]),
            ]),
          ],
        ),
      ]),
    );
    grid.replaceChildren(...cards);
  }

  function applyFilters() {
    const q = document.getElementById("searchInput").value.trim().toLowerCase();
    const muscle = document.getElementById("muscleFilter").value;
    const diff = document.getElementById("difficultyFilter").value;

    const filtered = allExercises.filter((ex) => {
      if (muscle !== "all" && ex.muscleGroup !== muscle) return false;
      if (diff !== "all" && ex.difficulty !== diff) return false;
      if (!q) return true;
      const haystack = `${ex.name} ${ex.englishName} ${ex.muscleGroup} ${(ex.secondaryMuscles || []).join(" ")}`.toLowerCase();
      return haystack.includes(q);
    });
    renderExercises(filtered);
  }

  function renderSkillAccordion(containerId, trees) {
    const container = document.getElementById(containerId);
    const items = trees.map((tree, idx) => {
      const headingId = `${containerId}-h-${idx}`;
      const collapseId = `${containerId}-c-${idx}`;
      const stepsList = el(
        "ol",
        { class: "list-group list-group-numbered list-group-flush" },
        (tree.steps || []).map((step) =>
          el("li", { class: "list-group-item d-flex flex-column flex-md-row justify-content-between gap-2 px-0" }, [
            el("div", {}, [
              el("div", { class: "fw-semibold", text: step.name }),
              el("div", { class: "small text-body-secondary", text: `${step.englishName} · Chuẩn: ${step.targetStandard}` }),
              step.commonMistake ? el("div", { class: "small text-warning-emphasis mt-1", text: `Lưu ý lỗi: ${step.commonMistake}` }) : null,
            ]),
            el("div", { class: "d-flex flex-wrap gap-1 align-items-start" }, [
              el("span", { class: "badge text-bg-light border text-body", text: `Lv ${step.level}` }),
              step.isHold ? el("span", { class: "badge text-bg-info-subtle text-info-emphasis", text: "Hold" }) : el("span", { class: "badge text-bg-primary-subtle text-primary-emphasis", text: "Reps" }),
              step.isMasterUpgrade ? el("span", { class: "badge text-bg-dark", text: "Master" }) : null,
            ]),
          ]),
        ),
      );

      return el("div", { class: "accordion-item" }, [
        el("h2", { class: "accordion-header", id: headingId }, [
          el(
            "button",
            {
              class: `accordion-button ${idx === 0 ? "" : "collapsed"}`,
              type: "button",
              "data-bs-toggle": "collapse",
              "data-bs-target": `#${collapseId}`,
              "aria-expanded": idx === 0 ? "true" : "false",
              "aria-controls": collapseId,
            },
            [
              el("div", { class: "d-flex flex-wrap align-items-center gap-2 me-2" }, [
                el("span", { class: "fw-bold", text: tree.title }),
                el("span", { class: "text-body-secondary small", text: `— ${tree.vietnameseTitle}` }),
                el("span", { class: "badge text-bg-primary-subtle text-primary-emphasis", text: `${tree.stepCount} bậc` }),
              ]),
            ],
          ),
        ]),
        el("div", { id: collapseId, class: `accordion-collapse collapse ${idx === 0 ? "show" : ""}`, "aria-labelledby": headingId, "data-bs-parent": `#${containerId}` }, [
          el("div", { class: "accordion-body" }, [
            el("p", { class: "small text-body-secondary mb-3", text: tree.subtitle }),
            stepsList,
          ]),
        ]),
      ]);
    });
    container.replaceChildren(...items);
  }

  function renderPresetGrid(containerId, presets) {
    const container = document.getElementById(containerId);
    const cards = presets.map((preset) =>
      el("div", { class: "col-md-6" }, [
        el("div", { class: "card h-100 border-0 shadow-sm" }, [
          el("div", { class: "card-body" }, [
            el("div", { class: "d-flex justify-content-between gap-2 mb-1" }, [
              el("h3", { class: "h6 fw-bold mb-0", text: preset.title }),
              el("span", { class: "badge text-bg-light border text-body-secondary", text: `Nghỉ ${preset.restSeconds}s` }),
            ]),
            el("p", { class: "small text-body-secondary mb-3", text: preset.subtitle }),
            el(
              "ul",
              { class: "list-unstyled small mb-0" },
              (preset.drills || []).map((d) =>
                el("li", { class: "d-flex justify-content-between py-1 border-top" }, [
                  el("span", { text: d.name }),
                  el("span", { class: "text-body-secondary fw-semibold ms-2", text: d.reps }),
                ]),
              ),
            ),
          ]),
        ]),
      ]),
    );
    container.replaceChildren(...cards);
  }

  function renderSus(sus) {
    const container = document.getElementById("susContainer");
    const badge = document.getElementById("susBadge");
    badge.textContent = sus.evidenceClass || "NOT_AVAILABLE";

    if (sus.status !== "published" || sus.overallScore === null || !sus.participantCount) {
      container.replaceChildren(
        el("div", { class: "hf-empty-state text-center" }, [
          el("div", { class: "fw-bold mb-2", text: sus.message || "Experimental data not yet published." }),
          el("p", { class: "small text-body-secondary mb-2", text: sus.limitations || "" }),
          el("div", { class: "small text-body-secondary", text: sus.methodology || "" }),
        ]),
      );
      return;
    }

    container.replaceChildren(
      el("div", { class: "text-center mb-3" }, [
        el("div", { class: "display-4 fw-bold text-primary", text: String(sus.overallScore) }),
        el("div", { class: "small text-body-secondary", text: `Điểm SUS trung bình (n = ${sus.participantCount})` }),
      ]),
    );
  }

  function renderPoseSpec(spec) {
    const container = document.getElementById("poseSpecContainer");
    const fl = spec.frontLeverModel;
    const pipe = spec.posePipeline;
    container.replaceChildren(
      el("ul", { class: "list-unstyled small mb-3" }, [
        el("li", { class: "mb-1" }, [el("strong", { text: "Mô hình: " }), `${fl.assetPath} (${fl.fileSizeBytes.toLocaleString("en-US")} bytes)`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Input / Output: " }), `[${fl.inputShape.join(", ")}] ${fl.inputType} → [${fl.outputShape.join(", ")}] Softmax`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "EMA / Confidence: " }), `alpha = ${pipe.emaAlpha}, minLikelihood = ${pipe.minLandmarkLikelihood}, smoothingWindow = ${fl.smoothingWindowFrames} frame`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Push-up hysteresis: " }), `< ${pipe.pushupHysteresis.downThresholdDeg}° (${pipe.pushupHysteresis.requiredDownFrames} frame) → > ${pipe.pushupHysteresis.upThresholdDeg}°`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Squat hysteresis: " }), `< ${pipe.squatHysteresis.downThresholdDeg}° (${pipe.squatHysteresis.requiredDownFrames} frame) → > ${pipe.squatHysteresis.upThresholdDeg}°`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Pull-up hysteresis: " }), `< ${pipe.pullupHysteresis.upThresholdDeg}° (${pipe.pullupHysteresis.requiredUpFrames} frame) → > ${pipe.pullupHysteresis.downThresholdDeg}°`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Plank thresholds: " }), `body >= ${pipe.plankThresholds.minBodyLineDeg}°, tilt <= ${pipe.plankThresholds.maxHorizonTiltDeg}°`]),
        el("li", { class: "mb-0" }, [el("strong", { text: "Ngưỡng tin cậy Front Lever: " }), `>= ${pipe.frontLeverThresholds.minGoodConfidence}`]),
      ]),
      el("div", { class: "mb-3 d-flex flex-wrap gap-1" }, fl.classes.map((c) => el("span", { class: "badge text-bg-light border text-body", text: `${c.id}: ${c.labelVi} (${c.key})` }))),
      el("div", { class: "alert alert-secondary small mb-0", text: spec.unavailableMetrics.note }),
    );
  }

  function renderPpg(ppg) {
    document.getElementById("ppgLabel").textContent = ppg.label;
    const tbody = document.getElementById("ppgTableBody");
    tbody.replaceChildren(
      ...ppg.scenarios.map((s) =>
        el("tr", {}, [
          el("td", { text: s.scenario }),
          el("td", { text: s.expectedBpm !== null ? `${s.expectedBpm} BPM` : "—" }),
          el("td", { text: s.maxAllowedErrorBpm !== null ? `±${s.maxAllowedErrorBpm}` : "—" }),
          el("td", { text: `${s.durationSeconds}s` }),
          el("td", {}, [el("code", { text: s.expectedReliability })]),
        ]),
      ),
    );

    const chartScenarios = ppg.scenarios.filter((s) => s.expectedBpm !== null && s.maxAllowedErrorBpm !== null);
    const width = 760;
    const height = 220;
    const pad = { top: 20, right: 20, bottom: 42, left: 48 };
    const innerW = width - pad.left - pad.right;
    const innerH = height - pad.top - pad.bottom;
    const maxBpm = 170;

    const svg = svgEl("svg", { viewBox: `0 0 ${width} ${height}`, role: "img" });
    for (const tick of [0, 50, 100, 150]) {
      const y = pad.top + innerH - (tick / maxBpm) * innerH;
      svg.appendChild(svgEl("line", { x1: pad.left, y1: y, x2: width - pad.right, y2: y, stroke: "rgba(148,163,184,0.35)", "stroke-dasharray": "4 4" }));
      const label = svgEl("text", { x: pad.left - 8, y: y + 4, "text-anchor": "end", fill: "currentColor", "font-size": 11 });
      label.textContent = String(tick);
      svg.appendChild(label);
    }

    const barSpace = innerW / Math.max(1, chartScenarios.length);
    chartScenarios.forEach((s, i) => {
      const barW = Math.min(44, barSpace * 0.62);
      const x = pad.left + i * barSpace + (barSpace - barW) / 2;
      const barH = (s.expectedBpm / maxBpm) * innerH;
      const y = pad.top + innerH - barH;
      const isNoisy = s.noiseStd >= 1.0;

      svg.appendChild(
        svgEl("rect", {
          x,
          y,
          width: barW,
          height: barH,
          rx: 6,
          fill: isNoisy ? "#f59e0b" : "#0ea5e9",
        }),
      );

      // Tolerance whisker
      const tolTop = pad.top + innerH - ((s.expectedBpm + s.maxAllowedErrorBpm) / maxBpm) * innerH;
      const tolBot = pad.top + innerH - ((s.expectedBpm - s.maxAllowedErrorBpm) / maxBpm) * innerH;
      const cx = x + barW / 2;
      svg.appendChild(svgEl("line", { x1: cx, y1: tolTop, x2: cx, y2: tolBot, stroke: "#0f172a", "stroke-width": 2 }));

      const valText = svgEl("text", { x: cx, y: Math.max(12, y - 6), "text-anchor": "middle", fill: "currentColor", "font-size": 11, "font-weight": 600 });
      valText.textContent = `${s.expectedBpm}±${s.maxAllowedErrorBpm}`;
      svg.appendChild(valText);

      const xText = svgEl("text", { x: cx, y: height - 16, "text-anchor": "middle", fill: "currentColor", "font-size": 10 });
      xText.textContent = isNoisy ? "75 (noisy)" : `${s.expectedBpm}`;
      svg.appendChild(xText);
    });

    document.getElementById("ppgChart").replaceChildren(svg);
  }

  async function loadJson(path) {
    const res = await fetch(path);
    if (!res.ok) throw new Error(`HTTP ${res.status} loading ${path}`);
    return res.json();
  }

  async function bootstrap() {
    initThemeToggle();
    initDownloadAndQr();

    try {
      const [catalog, ppg, sus, poseSpec] = await Promise.all([
        loadJson("./data/calisthenics_catalog.json"),
        loadJson("./data/experiments/ppg_metrics.json"),
        loadJson("./data/experiments/sus_results.json"),
        loadJson("./data/experiments/pose_spec.json"),
      ]);

      const s = catalog.summary;
      document.getElementById("statExercises").textContent = String(s.totalExercises);
      document.getElementById("statSkillTrees").textContent = String(s.staticSkillCount + s.dynamicSkillCount);
      document.getElementById("statSteps").textContent = String(s.totalProgressionSteps);
      document.getElementById("statPresets").textContent = String(s.basicWorkoutCount + s.supplementaryWorkoutCount);

      allExercises = catalog.exercises || [];
      const muscleSelect = document.getElementById("muscleFilter");
      for (const muscle of Object.keys(s.muscleGroupCounts || {})) {
        muscleSelect.appendChild(el("option", { value: muscle, text: `${muscle} (${s.muscleGroupCounts[muscle]})` }));
      }

      document.getElementById("searchInput").addEventListener("input", applyFilters);
      muscleSelect.addEventListener("change", applyFilters);
      document.getElementById("difficultyFilter").addEventListener("change", applyFilters);
      document.getElementById("resetFiltersBtn").addEventListener("click", () => {
        document.getElementById("searchInput").value = "";
        muscleSelect.value = "all";
        document.getElementById("difficultyFilter").value = "all";
        applyFilters();
      });

      renderExercises(allExercises);
      renderSkillAccordion("staticSkillsAccordion", catalog.staticSkillTrees || []);
      renderSkillAccordion("dynamicSkillsAccordion", catalog.dynamicSkillTrees || []);
      renderPresetGrid("basicWorkoutsGrid", catalog.basicWorkouts || []);
      renderPresetGrid("suppWorkoutsGrid", catalog.supplementaryWorkouts || []);
      renderSus(sus);
      renderPoseSpec(poseSpec);
      renderPpg(ppg);
    } catch (err) {
      document.getElementById("catalogCount").textContent = `Không tải được dữ liệu: ${err.message}`;
    }
  }

  document.addEventListener("DOMContentLoaded", bootstrap);
})();
