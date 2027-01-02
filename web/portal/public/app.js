(() => {
  "use strict";

  const PAGE_SIZE = 12;
  const THEME_STORAGE_KEY = "healthflow_portal_theme";
  const config = window.HEALTHFLOW_PORTAL_CONFIG || {};
  const ASSET_BASE = (document.body?.dataset.portalBase || ".").replace(/\/$/, "");

  let allExercises = [];
  let visibleCount = PAGE_SIZE;

  function assetPath(relPath) {
    return `${ASSET_BASE}/${String(relPath).replace(/^\.?\//, "")}`;
  }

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

  function setText(id, value) {
    const node = document.getElementById(id);
    if (node) node.textContent = String(value);
  }

  function initThemeToggle() {
    const btn = document.getElementById("themeToggle");
    const root = document.documentElement;
    if (!btn) return;

    const applyTheme = (mode) => {
      root.setAttribute("data-bs-theme", mode);
      btn.textContent = mode === "dark" ? "Giao diện sáng" : "Giao diện tối";
      btn.setAttribute("aria-pressed", String(mode === "dark"));
    };

    try {
      const saved = window.localStorage.getItem(THEME_STORAGE_KEY);
      if (saved === "dark" || saved === "light") applyTheme(saved);
    } catch (_) {
      // Ignore storage access errors in private browsing contexts.
    }

    btn.addEventListener("click", () => {
      const next = root.getAttribute("data-bs-theme") === "dark" ? "light" : "dark";
      applyTheme(next);
      try {
        window.localStorage.setItem(THEME_STORAGE_KEY, next);
      } catch (_) {
        // Ignore storage errors.
      }
    });
  }

  function initNavCollapse() {
    const nav = document.getElementById("mainNav");
    if (!nav) return;
    nav.addEventListener("click", (event) => {
      const link = event.target.closest('a[href*="#"]');
      if (link) {
        window.bootstrap?.Collapse.getInstance(nav)?.hide();
      }
    });
  }

  function initDownloadAndQr() {
    const apkBtn = document.getElementById("apkDownloadBtn");
    const qrBox = document.getElementById("qrBox");
    if (!apkBtn && !qrBox && !document.getElementById("heroVersion")) return;

    const version = config.appVersion || "2.2.0+8";
    setText("heroVersion", version);
    setText("apkVersion", version);

    const repoLink = document.getElementById("repoLink");
    if (config.repositoryUrl && repoLink) repoLink.href = config.repositoryUrl;

    const apkBadge = document.getElementById("apkStatusBadge");
    const checksumWrap = document.getElementById("apkChecksumWrap");

    if (apkBtn && typeof config.apkDownloadUrl === "string" && config.apkDownloadUrl.startsWith("https://")) {
      apkBtn.href = config.apkDownloadUrl;
      apkBtn.classList.remove("disabled");
      apkBtn.removeAttribute("aria-disabled");
      apkBtn.removeAttribute("tabindex");
      apkBtn.textContent = `Tải HealthFlow v${version}`;
      if (apkBadge) apkBadge.textContent = "Đã sẵn sàng tải về";
      if (config.apkSha256 && checksumWrap) {
        setText("apkChecksum", config.apkSha256);
        checksumWrap.hidden = false;
      }
    }

    const qrTargetUrl = config.downloadPageUrl || config.portalUrl;
    if (qrBox && config.qrImagePath && qrTargetUrl && qrTargetUrl.startsWith("https://")) {
      qrBox.className = "my-1";
      qrBox.replaceChildren(
        el("img", {
          src: config.qrImagePath,
          alt: `Mã QR tự động tải HealthFlow (${qrTargetUrl})`,
          class: "hf-qr-image",
        }),
      );
      setText("qrCaption", "Quét mã để tự động tải theo thiết bị");
    }
  }

  function difficultyBadgeClass(diff) {
    if (diff === "beginner") return "hf-mini-badge hf-badge-green";
    if (diff === "advanced") return "hf-mini-badge hf-badge-pink";
    return "hf-mini-badge hf-badge-orange";
  }

  function openExerciseModal(exercise) {
    setText("exerciseModalTitle", exercise.name);
    setText(
      "exerciseModalSubtitle",
      `${exercise.englishName || ""} · ${exercise.muscleGroup} · ${exercise.difficultyLabel}`.replace(/^\s*·\s*/, ""),
    );

    const details = [
      el("div", { class: "row g-3 mb-3 align-items-center" }, [
        el("div", { class: "col-sm-4 text-center" }, [
          el("img", {
            src: assetPath(exercise.image),
            alt: exercise.name,
            class: "img-fluid rounded-4 p-2",
            style: "max-height:168px;object-fit:contain;background:var(--hf-bg);",
          }),
        ]),
        el("div", { class: "col-sm-8 small" }, [
          el("p", { class: "mb-2" }, [el("strong", { text: "Gợi ý tập: " }), exercise.defaultReps || "—"]),
          el("p", { class: "mb-2" }, [el("strong", { text: "Cường độ (MET): " }), String(exercise.met || "—")]),
          el("p", { class: "mb-2" }, [el("strong", { text: "Cơ phối hợp: " }), (exercise.secondaryMuscles || []).join(", ") || "—"]),
          el("p", { class: "mb-0" }, [el("strong", { text: "Nhịp thở: " }), exercise.breathingTip || "—"]),
        ]),
      ]),
    ];

    if ((exercise.steps || []).length > 0) {
      details.push(el("h6", { class: "fw-bold mb-2", text: "Cách thực hiện" }));
      details.push(el("ol", { class: "small mb-3 ps-3" }, exercise.steps.map((s) => el("li", { class: "mb-1", text: s }))));
    }

    if (exercise.commonMistake) {
      details.push(
        el("div", { class: "p-3 rounded-4 small", style: "background:var(--hf-orange-tint);" }, [
          el("strong", { text: "Lưu ý kỹ thuật: " }),
          exercise.commonMistake,
        ]),
      );
    }

    document.getElementById("exerciseModalBody").replaceChildren(...details);
    bootstrap.Modal.getOrCreateInstance(document.getElementById("exerciseModal")).show();
  }

  function getFilteredExercises() {
    const query = document.getElementById("searchInput").value.trim().toLowerCase();
    const muscle = document.getElementById("muscleFilter").value;
    const diff = document.getElementById("difficultyFilter").value;

    return allExercises.filter((ex) => {
      if (muscle !== "all" && ex.muscleGroup !== muscle) return false;
      if (diff !== "all" && ex.difficulty !== diff) return false;
      if (!query) return true;
      return `${ex.name} ${ex.englishName} ${ex.muscleGroup}`.toLowerCase().includes(query);
    });
  }

  function renderExerciseGrid() {
    const grid = document.getElementById("exerciseGrid");
    const moreWrap = document.getElementById("catalogMoreWrap");
    const filtered = getFilteredExercises();

    setText("catalogCount", `Hiển thị ${Math.min(visibleCount, filtered.length)} / ${filtered.length} bài tập`);

    if (filtered.length === 0) {
      moreWrap.hidden = true;
      grid.replaceChildren(
        el("div", { class: "col-12" }, [
          el("div", { class: "hf-card p-5 text-center hf-muted", text: "Chưa tìm thấy bài tập phù hợp. Thử đổi từ khóa hoặc đặt lại bộ lọc nhé." }),
        ]),
      );
      return;
    }

    const slice = filtered.slice(0, visibleCount);
    grid.replaceChildren(
      ...slice.map((ex) =>
        el("div", { class: "col-12 col-sm-6 col-lg-4 col-xl-3" }, [
          el("article", {
            class: "hf-exercise-card h-100 d-flex flex-column",
            role: "button",
            tabindex: "0",
            onclick: () => openExerciseModal(ex),
            onkeydown: (e) => {
              if (e.key === "Enter" || e.key === " ") {
                e.preventDefault();
                openExerciseModal(ex);
              }
            },
          }, [
            el("img", { src: assetPath(ex.image), alt: ex.name, class: "card-img-top hf-exercise-thumb", loading: "lazy" }),
            el("div", { class: "p-3 d-flex flex-column flex-grow-1" }, [
              el("div", { class: "d-flex justify-content-between align-items-center gap-2 mb-2" }, [
                el("span", { class: "hf-mini-badge hf-badge-blue", text: ex.muscleGroup }),
                el("span", { class: difficultyBadgeClass(ex.difficulty), text: ex.difficultyLabel }),
              ]),
              el("h3", { class: "h6 fw-bold mb-1", text: ex.name }),
              el("div", { class: "small hf-muted mb-2", text: ex.englishName || "" }),
              el("div", { class: "small fw-semibold mt-auto", style: "color:var(--hf-primary);", text: ex.defaultReps || "" }),
            ]),
          ]),
        ]),
      ),
    );

    const remaining = filtered.length - slice.length;
    moreWrap.hidden = remaining <= 0;
    if (remaining > 0) {
      setText("showMoreBtn", `Xem thêm ${Math.min(PAGE_SIZE, remaining)} bài tập (còn ${remaining})`);
    }
  }

  function renderSkillTrees(containerId, trees) {
    const acc = document.getElementById(containerId);
    acc.replaceChildren(
      ...trees.map((tree, idx) => {
        const headingId = `${containerId}-head-${idx}`;
        const collapseId = `${containerId}-col-${idx}`;
        return el("div", { class: "accordion-item" }, [
          el("h3", { class: "accordion-header", id: headingId }, [
            el("button", {
              class: `accordion-button ${idx === 0 ? "" : "collapsed"}`,
              type: "button",
              "data-bs-toggle": "collapse",
              "data-bs-target": `#${collapseId}`,
              "aria-expanded": idx === 0 ? "true" : "false",
              "aria-controls": collapseId,
            }, [
              el("div", { class: "d-flex flex-wrap align-items-center gap-2 w-100 pe-2" }, [
                el("span", { class: "fw-bold", text: tree.title || tree.id }),
                tree.vietnameseTitle ? el("span", { class: "small hf-muted", text: `· ${tree.vietnameseTitle}` }) : null,
                el("span", { class: "hf-mini-badge hf-badge-green ms-auto", text: `${tree.stepCount} bậc` }),
              ]),
            ]),
          ]),
          el("div", {
            id: collapseId,
            class: `accordion-collapse collapse ${idx === 0 ? "show" : ""}`,
            "aria-labelledby": headingId,
            "data-bs-parent": `#${containerId}`,
          }, [
            el("div", { class: "accordion-body" }, [
              tree.subtitle ? el("p", { class: "small hf-muted mb-3", text: tree.subtitle }) : null,
              el("div", { class: "row g-2" }, tree.steps.map((step) =>
                el("div", { class: "col-md-6" }, [
                  el("div", { class: "p-3 rounded-4 h-100", style: "background:var(--hf-bg);border:1px solid var(--hf-border);" }, [
                    el("div", { class: "d-flex justify-content-between align-items-center mb-1" }, [
                      el("span", { class: "hf-mini-badge hf-badge-green", text: `Bậc ${step.level}` }),
                      el("span", { class: "small fw-semibold", style: "color:var(--hf-primary);", text: step.targetStandard || "" }),
                    ]),
                    el("div", { class: "fw-bold small", text: step.name }),
                    step.englishName ? el("div", { class: "small hf-muted", text: step.englishName }) : null,
                  ]),
                ]),
              )),
            ]),
          ]),
        ]);
      }),
    );
  }

  function renderWorkouts(containerId, workouts, badgeClass) {
    const grid = document.getElementById(containerId);
    grid.replaceChildren(
      ...workouts.map((w) =>
        el("div", { class: "col-md-6" }, [
          el("div", { class: "hf-card p-4 h-100" }, [
            el("div", { class: "d-flex justify-content-between align-items-start gap-2 mb-2" }, [
              el("h3", { class: "h6 fw-bold mb-0", text: w.title }),
              el("span", { class: `hf-mini-badge ${badgeClass}`, text: `${w.drillCount} bài` }),
            ]),
            w.subtitle ? el("p", { class: "small hf-muted mb-3", text: w.subtitle }) : null,
            el("ul", { class: "small list-unstyled mb-0" }, w.drills.map((d) =>
              el("li", { class: "d-flex justify-content-between gap-2 py-1 border-top hf-border-subtle" }, [
                el("span", { text: d.name }),
                el("span", { class: "hf-muted text-nowrap", text: d.target || "" }),
              ]),
            )),
          ]),
        ]),
      ),
    );
  }

  function renderSusSummary(sus) {
    const elSus = document.getElementById("susSummary");
    if (sus && sus.status === "published" && typeof sus.overallScore === "number") {
      elSus.replaceChildren(
        el("p", { class: "mb-1" }, [el("strong", { text: `Điểm SUS: ${sus.overallScore.toFixed(1)} / 100` })]),
        el("p", { class: "mb-0", text: `Tổng hợp từ ${sus.participantCount} người dùng thực tế.` }),
      );
      return;
    }
    elSus.textContent = "Đang tổng hợp khảo sát người dùng thực tế (SUS) để cập nhật trong đợt phát hành tiếp theo.";
  }

  function renderPoseSpec(spec) {
    const container = document.getElementById("poseSpecContainer");
    const fl = spec.frontLeverModel;
    const pipe = spec.posePipeline;
    container.replaceChildren(
      el("ul", { class: "list-unstyled mb-3" }, [
        el("li", { class: "mb-1" }, [el("strong", { text: "Detector: " }), pipe.detector]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Model Front Lever: " }), `${(fl.fileSizeBytes / 1024).toFixed(1)} KB, input [${fl.inputShape.join(", ")}] → output [${fl.outputShape.join(", ")}]`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Làm mượt EMA: " }), `alpha = ${pipe.emaAlpha}, minLikelihood = ${pipe.minLandmarkLikelihood}`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Push-up: " }), `< ${pipe.pushupHysteresis.downThresholdDeg}° (${pipe.pushupHysteresis.requiredDownFrames} frame) → > ${pipe.pushupHysteresis.upThresholdDeg}°`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Squat: " }), `< ${pipe.squatHysteresis.downThresholdDeg}° (${pipe.squatHysteresis.requiredDownFrames} frame) → > ${pipe.squatHysteresis.upThresholdDeg}°`]),
        el("li", { class: "mb-1" }, [el("strong", { text: "Pull-up: " }), `< ${pipe.pullupHysteresis.upThresholdDeg}° (${pipe.pullupHysteresis.requiredUpFrames} frame) → > ${pipe.pullupHysteresis.downThresholdDeg}°`]),
        el("li", { class: "mb-0" }, [el("strong", { text: "Plank: " }), `body ≥ ${pipe.plankThresholds.minBodyLineDeg}°, tilt ≤ ${pipe.plankThresholds.maxHorizonTiltDeg}°`]),
      ]),
      el("div", { class: "d-flex flex-wrap gap-1" }, fl.classes.map((c) => el("span", { class: "hf-mini-badge hf-badge-green", text: c.labelVi }))),
    );
  }

  function renderPpgChart(scenarios) {
    const chartWrap = document.getElementById("ppgChart");
    const width = 620;
    const height = 210;
    const pad = { top: 20, right: 16, bottom: 40, left: 42 };
    const innerW = width - pad.left - pad.right;
    const innerH = height - pad.top - pad.bottom;
    const maxBpm = Math.max(160, ...scenarios.map((s) => s.expectedBpm + (s.maxAllowedErrorBpm || 0)));

    const svg = svgEl("svg", { viewBox: `0 0 ${width} ${height}`, role: "img" });
    [0, 40, 80, 120, 160].forEach((tick) => {
      const y = pad.top + innerH - (tick / maxBpm) * innerH;
      svg.appendChild(svgEl("line", { x1: pad.left, y1: y, x2: width - pad.right, y2: y, stroke: "rgba(102,117,109,0.22)", "stroke-dasharray": "4 4" }));
      const label = svgEl("text", { x: pad.left - 8, y: y + 4, "text-anchor": "end", fill: "currentColor", "font-size": 11 });
      label.textContent = String(tick);
      svg.appendChild(label);
    });

    const barGap = innerW / scenarios.length;
    const barW = Math.min(34, barGap * 0.56);
    scenarios.forEach((s, i) => {
      const cx = pad.left + i * barGap + barGap / 2;
      const barH = (s.expectedBpm / maxBpm) * innerH;
      const y = pad.top + innerH - barH;
      svg.appendChild(svgEl("rect", { x: cx - barW / 2, y, width: barW, height: barH, rx: 6, fill: s.noiseStd > 0.2 ? "#EAA54B" : "#23865B", opacity: "0.9" }));
      const lbl = svgEl("text", { x: cx, y: height - 16, "text-anchor": "middle", fill: "currentColor", "font-size": 10 });
      lbl.textContent = `${s.expectedBpm}`;
      svg.appendChild(lbl);
    });
    chartWrap.replaceChildren(svg);
  }

  function renderPpgSection(ppg) {
    setText("ppgLabel", "Kịch bản kiểm thử tín hiệu giả lập");
    const bpmScenarios = ppg.scenarios.filter((s) => typeof s.expectedBpm === "number");
    renderPpgChart(bpmScenarios);

    document.getElementById("ppgTableBody").replaceChildren(
      ...ppg.scenarios.map((s) =>
        el("tr", {}, [
          el("td", { text: s.scenario }),
          el("td", { text: s.expectedBpm === null ? "—" : `${s.expectedBpm}` }),
          el("td", { text: s.maxAllowedErrorBpm === null ? "—" : `±${s.maxAllowedErrorBpm}` }),
          el("td", { text: `${s.durationSeconds}s` }),
        ]),
      ),
    );
  }

  async function loadJson(path) {
    const res = await fetch(path);
    if (!res.ok) throw new Error(`HTTP ${res.status}: ${path}`);
    return res.json();
  }

  function applyCatalogSummary(summary) {
    setText("statExercises", summary.totalExercises);
    setText("statSkillTrees", summary.staticSkillCount + summary.dynamicSkillCount);
    setText("statSteps", summary.totalProgressionSteps);
    setText("statPresets", summary.basicWorkoutCount + summary.supplementaryWorkoutCount);
  }

  function initExercisesExplorer(catalog) {
    if (!document.getElementById("exerciseGrid")) return;

    allExercises = catalog.exercises;
    const muscleFilter = document.getElementById("muscleFilter");
    Object.keys(catalog.summary.muscleGroupCounts).forEach((group) => {
      muscleFilter.appendChild(el("option", { value: group, text: `${group} (${catalog.summary.muscleGroupCounts[group]})` }));
    });

    const resetAndRender = () => {
      visibleCount = PAGE_SIZE;
      renderExerciseGrid();
    };
    document.getElementById("searchInput").addEventListener("input", resetAndRender);
    muscleFilter.addEventListener("change", resetAndRender);
    document.getElementById("difficultyFilter").addEventListener("change", resetAndRender);
    document.getElementById("resetFiltersBtn").addEventListener("click", () => {
      document.getElementById("searchInput").value = "";
      muscleFilter.value = "all";
      document.getElementById("difficultyFilter").value = "all";
      resetAndRender();
    });
    document.getElementById("showMoreBtn").addEventListener("click", () => {
      visibleCount += PAGE_SIZE;
      renderExerciseGrid();
    });

    renderExerciseGrid();
  }

  function initProgressionsPage(catalog) {
    if (!document.getElementById("staticSkillsAccordion")) return;

    renderSkillTrees("staticSkillsAccordion", catalog.staticSkillTrees);
    renderSkillTrees("dynamicSkillsAccordion", catalog.dynamicSkillTrees);
    renderWorkouts("basicWorkoutsGrid", catalog.basicWorkouts, "hf-badge-green");
    renderWorkouts("suppWorkoutsGrid", catalog.supplementaryWorkouts, "hf-badge-blue");
  }

  async function initCatalogPages() {
    const needsCatalog =
      document.getElementById("statExercises") ||
      document.getElementById("exerciseGrid") ||
      document.getElementById("staticSkillsAccordion");
    if (!needsCatalog) return;

    try {
      const catalog = await loadJson(assetPath("data/calisthenics_catalog.json"));
      applyCatalogSummary(catalog.summary);
      initExercisesExplorer(catalog);
      initProgressionsPage(catalog);
    } catch (err) {
      console.error("Failed to load HealthFlow catalog data:", err);
      setText("catalogCount", "Chưa tải được dữ liệu bài tập. Vui lòng tải lại trang.");
    }
  }

  async function initTechPage() {
    const needsTech =
      document.getElementById("susSummary") ||
      document.getElementById("poseSpecContainer") ||
      document.getElementById("ppgTableBody");
    if (!needsTech) return;

    try {
      const [ppg, sus, poseSpec] = await Promise.all([
        loadJson(assetPath("data/experiments/ppg_metrics.json")),
        loadJson(assetPath("data/experiments/sus_results.json")),
        loadJson(assetPath("data/experiments/pose_spec.json")),
      ]);
      renderSusSummary(sus);
      renderPoseSpec(poseSpec);
      renderPpgSection(ppg);
    } catch (err) {
      console.error("Failed to load HealthFlow experiment data:", err);
      setText("poseSpecContainer", "Chưa tải được thông số kỹ thuật. Vui lòng tải lại trang.");
    }
  }

  async function init() {
    initThemeToggle();
    initNavCollapse();
    initDownloadAndQr();
    await Promise.all([initCatalogPages(), initTechPage()]);
  }

  document.addEventListener("DOMContentLoaded", init);
})();
