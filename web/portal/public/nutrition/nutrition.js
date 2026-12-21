import {
  initialProfile,
  plan,
  shopping,
  servings,
  choices,
  csv,
  totals,
  sum,
  fold,
} from "./planner.js";
const $ = (s) => document.querySelector(s),
  main = $("#main"),
  dialog = $("dialog");
const get = async (file) => {
  const r = await fetch("./assets/" + file);
  if (!r.ok) throw Error(file);
  return r.json();
};
const key = "healthflow_nutrition_v1";
let icons, foods, recipes, ingredients, options, config, db;
let tab,
  date,
  step,
  draft,
  activeDay = 0,
  query = "",
  filter = "all",
  group = "",
  limit = 24,
  period = 7,
  photo = "",
  timer,
  remote = [],
  cart = [],
  mix = [],
  mixName = "",
  mixServings = 1,
  selectedMeal,
  request = 0;
const esc = (v) =>
  String(v ?? "").replace(
    /[&<>"']/g,
    (c) =>
      ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[
        c
      ],
  );
const money = (v) => Math.round(v).toLocaleString("vi-VN") + "đ";
const num = (v) => Number(v.toFixed(1)).toLocaleString("vi-VN");
const icon = (k) =>
  icons[k] ? "<" + 'span aria-hidden="true">' + icons[k] + "</span>" : "";
const btn = (a, label, i = "", style = "outline", v = "") =>
  `<button type="button" class="${style}" data-act="${a}" data-v="${esc(v)}">${icon(i)}${esc(label)}</button>`;
const ib = (a, label, i, v = "") =>
  `<button type="button" aria-label="${esc(label)}" title="${esc(label)}" data-act="${a}" data-v="${esc(v)}" class="round">${icon(i)}</button>`;
const link = (id, label, i = "", style = "soft") =>
  `<a class="btn ${style}" href="#${id}">${icon(i)}${label}</a>`;
const field = (label, id, val = "", attrs = "") =>
  `<label>${label}<input id="${id}" value="${esc(val)}" ${attrs}></label>`;
const number = (label, id, v, min = 0, max = 100000, step = 1) =>
  field(
    label,
    id,
    v,
    `type="number" min="${min}" max="${max}" step="${step}" required`,
  );
const select = (label, id, opts, val) =>
  `<label>${label}<select id="${id}">${Object.entries(opts)
    .map(
      ([k, v]) =>
        `<option value="${esc(k)}" ${String(val) === k ? "selected" : ""}>${esc(v)}</option>`,
    )
    .join("")}</select></label>`;
const valid = () =>
  [...dialog.querySelectorAll("input,select")].every((i) => i.reportValidity());
const row = (...parts) => `<div class="group">${parts.join("")}</div>`;
const card = (content, style = "") =>
  `<section class="card stack ${style}">${content}</section>`;
const bar = (v, g, c = "") =>
  `<div class="bar"><i style="width:${Math.min(100, (100 * v) / (g || 1))}%;${c ? "background:" + c : ""}"></i></div>`;
const header = (title, actions = "") =>
  `<div class="between"><h1>${title}</h1>${actions}</div>`;
const empty = (t) => `<div class="empty">${t}</div>`;
const metric = (label, v) =>
  `<div><small>${label}</small><div class="metric">${v}</div></div>`;
const today = () => {
  let d = new Date();
  return new Date(+d - d.getTimezoneOffset() * 60000)
    .toISOString()
    .slice(0, 10);
};
function shift(day, n) {
  const d = new Date(day + "T12:00Z");
  d.setUTCDate(d.getUTCDate() + n);
  return d.toISOString().slice(0, 10);
}
const fmt = (d) => d.split("-").reverse().join("/");
const uid = () => crypto.randomUUID();
const byId = (id) =>
  foods.find((f) => f.id === id) ||
  ingredients.find((f) => f.id === id) ||
  recipes.find((f) => f.id === id) ||
  db.custom.find((f) => f.id === id) ||
  remote.find((f) => f.id === id) ||
  db.saved.find((f) => f.id === id);
const dayLog = (d = date) =>
  db.log
    .filter((x) => x.date === d)
    .sort((a, b) => a.time.localeCompare(b.time));
const water = (d = date) => sum(db.water[d] || [], (v) => v);
const amount = (f) =>
  f.servingGrams ? num(f.servingGrams) + " g" : f.unit || "1 phần";
const foodIcon = {
  "Món nước": "mon_nuoc",
  "Món cơm/xôi": "com_xoi",
  "Món kho/xào": "kho_xao",
  "Món chiên/nướng": "chien_nuong",
  "Món bánh": "mon_banh",
  "Món luộc": "luoc",
  "Món gỏi/nộm": "goi_nom",
  "Món canh/lẩu": "canh_lau",
  "Món tráng miệng/chè": "trang_mieng",
};
function pic(f, wide = false) {
  const pos = f.id.match(/^sr-(\d+)-/)?.[1] - 1;
  if (pos >= 0 && pos < 63)
    return `<span aria-hidden="true" class="thumb recipe ${wide ? "wide" : ""}" style="background-image:url(assets/recipes_${1 + Math.floor(pos / 16)}.jpg);background-position:${1 + (pos % 4) * 32.67}% ${wide ? 8 + (Math.floor(pos / 4) % 4) * 28 : 1 + (Math.floor(pos / 4) % 4) * 32.67}%"></span>`;
  return `<img class="thumb ${wide ? "wide" : ""}" alt="" loading="lazy" src="assets/food_${foodIcon[f.group] || (f.id.startsWith("vn-") ? "drink" : "default")}.jpg">`;
}
function item(f, action = "food", v = f.id, sub = "") {
  return `<button class="item" data-act="${action}" data-v="${esc(v)}">${pic(f)}<span class="grow"><b>${esc(f.name)}</b><small>${esc(sub || num(f.calories) + " kcal · " + amount(f))}</small></span>${icon("chevron-right")}</button>`;
}
function modal(title, body, foot = "") {
  dialog.innerHTML = `<div class="between dhead"><h2 id="caption">${esc(title)}</h2>${ib("close", "Đóng", "x")}</div><div class="dbody stack">${body}<div role="alert" id="error" hidden></div></div>${foot ? '<div class="between dfoot">' + foot + "</div>" : ""}`;
  if (!dialog.open) dialog.showModal();
  dialog.scrollTop = 0;
  animate(dialog.querySelector(".dbody"), [
    { opacity: 0.4, transform: "translateY(10px)" },
    { opacity: 1, transform: "none" },
  ]);
}
function notify(s, screen = tab) {
  if (dialog.open) {
    const el = $("#error");
    el.hidden = false;
    el.textContent = s;
    el.scrollIntoView({ block: "nearest" });
    return;
  }
  $("#notice").dataset.screen = screen;
  $("#notice").textContent = s;
  clearTimeout(timer);
  timer = setTimeout(() => ($("#notice").textContent = ""), 2300);
}
function persist() {
  try {
    localStorage.setItem(key, JSON.stringify(db));
    return true;
  } catch {
    notify(
      "Trình duyệt không lưu được dữ liệu. Hãy kiểm tra dung lượng hoặc quyền lưu trữ.",
    );
    return false;
  }
}
function done(msg = "") {
  dialog.close();
  render();
  if (persist() && msg) notify(msg);
}
const primaryTabs = ["today", "food", "stats"];
const primary = (t) => (["planner", "shop"].includes(t) ? "food" : t);
const motion = matchMedia("(prefers-reduced-motion: reduce)");
function animate(el, frames, options) {
  if (el && !motion.matches)
    el.animate(frames, {
      duration: 320,
      easing: "cubic-bezier(.2,.75,.25,1)",
      ...options,
    });
}
function render() {
  const previous = tab,
    previousValue = main.querySelector("[data-counter]")?.dataset.counter;
  const scroll = [...main.querySelectorAll(".diary>.stack")].map(
    (el) => el.scrollTop,
  );
  tab = location.hash.slice(1);
  if (![...primaryTabs, "shop", "planner"].includes(tab)) tab = "today";
  const active = primary(tab);
  if ($("#notice").dataset.screen !== tab) $("#notice").textContent = "";
  document.body.dataset.screen = tab;
  document.body.dataset.backdrop = active;
  $("#bar").innerHTML =
    `<div class="shell"><a href="../" class="brand" title="Trang chủ HealthFlow">${icon("arrow-left")}Dinh dưỡng</a>
 <nav aria-label="Dinh dưỡng">${primaryTabs.map((k, i) => `<a href="#${k}" ${k === active ? 'aria-current="page"' : ""}>${["Hôm nay", "Thực đơn", "Thống kê"][i]}</a>`).join("")}</nav>
 <div class="row theme">${["planner", "shop"].map((k, i) => `<a class="round" href="#${k}" title="${i ? "Danh sách đi chợ" : "Lập thực đơn"}" aria-label="${i ? "Danh sách đi chợ" : "Lập thực đơn"}" ${tab === k ? 'aria-current="page"' : ""}>${icon(i ? "shopping-basket" : "calendar-days")}</a>`).join("")}${ib("theme", "Đổi giao diện", document.documentElement.dataset.bsTheme === "dark" ? "sun" : "moon")}${ib("settings", "Mục tiêu và nhắc bữa", "alarm-clock")}</div></div>`;
  main.className = "stack";
  main.innerHTML = {
    today: journal,
    food: library,
    planner: menu,
    shop: grocery,
    stats,
  }[tab]();
  if (previous !== tab) {
    const direction =
      primaryTabs.indexOf(active) - primaryTabs.indexOf(primary(previous));
    animate(main, [
      {
        opacity: 0.35,
        transform: "translateX(" + Math.sign(direction) * 24 + "px)",
      },
      { opacity: 1, transform: "none" },
    ]);
    main
      .querySelectorAll(".diary>.stack>section,.report>.card,.tiles>.tile")
      .forEach((el, i) => {
        if (i < 10)
          animate(
            el,
            [
              { opacity: 0, transform: "translateY(28px)" },
              { opacity: 1, transform: "none" },
            ],
            { duration: 450, delay: i * 45, fill: "backwards" },
          );
      });
  } else
    main
      .querySelectorAll(".diary>.stack")
      .forEach((el, i) => (el.scrollTop = scroll[i] || 0));
  const counter = main.querySelector("[data-counter]");
  if (counter && !motion.matches) {
    const end = Number(counter.dataset.counter),
      start = Number(previousValue || 0),
      begin = performance.now();
    if (start !== end) {
      function frame(now) {
        if (!counter.isConnected) return;
        const t = Math.min(1, Math.max(0, (now - begin) / 800));
        counter.textContent = Math.round(end + (start - end) * (1 - t) ** 3);
        if (t < 1) requestAnimationFrame(frame);
      }
      requestAnimationFrame(frame);
      const gauge = $(".gauge circle:last-child");
      animate(
        gauge,
        [
          {
            strokeDashoffset: String(
              100 -
                Math.min(100, (start * 100) / (db.goals.calories || Infinity)),
            ),
          },
          { strokeDashoffset: gauge.getAttribute("stroke-dashoffset") },
        ],
        { duration: 800 },
      );
    }
  }
}

function navigate(t) {
  dialog.close();
  if (location.hash === "#" + t) {
    render();
    window.scrollTo(0, 0);
  } else location.hash = t;
}
window.addEventListener("hashchange", () => {
  dialog.close();
  render();
  window.scrollTo(0, 0);
});
const mealNames = () => options.MealType;
const dayNames = {
  1: "Thứ Hai",
  2: "Thứ Ba",
  3: "Thứ Tư",
  4: "Thứ Năm",
  5: "Thứ Sáu",
  6: "Thứ Bảy",
  7: "Chủ nhật",
};
const macro = {
  protein: "Đạm",
  carbs: "Tinh bột",
  fat: "Chất béo",
  fiber: "Chất xơ",
  sugar: "Đường",
  sodium: "Natri",
  calcium: "Canxi",
  iron: "Sắt",
};
const unit = (k) => (["iron", "calcium", "sodium"].includes(k) ? "mg" : "g");
const defaultMeal = () => {
  let h = new Date().getHours();
  return h < 10 ? "breakfast" : h < 14 ? "lunch" : h < 17 ? "snack" : "dinner";
};
function dates() {
  const label =
    date === today() ? "Hôm nay" : date > today() ? "Kế hoạch" : "Đã qua";
  const day = new Intl.DateTimeFormat("vi-VN", {
    weekday: "short",
    day: "2-digit",
    month: "2-digit",
  }).format(new Date(date + "T12:00"));
  return `<div class="date-nav">${ib("prev", "Ngày trước", "chevron-left")}<label>${icon("calendar-days")}${day} · ${label}<input aria-label="Ngày nhật ký" id="date" type="date" value="${date}"></label>${date !== today() ? ib("today", "Về hôm nay", "rotate-ccw") : ""}${ib("next", "Ngày sau", "chevron-right")}</div>`;
}
function energy(m, g) {
  const percent = g.calories ? Math.round((m.calories * 100) / g.calories) : 0;
  const remaining = g.calories - Math.round(m.calories);
  const keys = ["protein", "carbs", "fat"];
  const title =
    date === today()
      ? "Tổng calo hôm nay"
      : (date > today() ? "Calo dự kiến " : "Tổng calo ") + fmt(date);
  return `<section class="energy stack">
 <div class="row"><div class="grow"><h2>${icon("flame")} ${title}</h2>
 <strong data-counter="${Math.round(m.calories)}">${Math.round(m.calories)}</strong>
 <span>${g.calories ? "trên " + g.calories + " kcal mục tiêu" : "kcal đã ghi"}</span>
 ${btn("settings", g.calories ? (remaining < 0 ? "Vượt " : "Còn ") + Math.abs(remaining) + " kcal" : "Đặt mục tiêu", "sliders-horizontal", "goal")}</div>
 <div class="gauge"><svg viewBox="0 0 110 110" aria-hidden="true"><circle cx="55" cy="55" r="49"/><circle cx="55" cy="55" r="49" pathLength="100" stroke-dasharray="100" stroke-dashoffset="${100 - Math.min(100, percent)}"/></svg>${g.calories ? percent + "%" : icon("flame")}</div></div>
 <div class="nutrients">${keys.map((k, i) => `<div><span>${["Protein", "Carb", "Fat"][i]}</span><b>${num(m[k])} g</b>${g[k] ? bar(m[k], g[k], "white") + "<small>/ " + g[k] + " g</small>" : ""}</div>`).join("")}</div></section>`;
}
function journal() {
  const log = dayLog(),
    m = totals(log),
    g = db.goals;
  const meals = Object.entries(mealNames())
    .map(([k, title], i) => {
      const entries = log.filter((e) => e.meal === k),
        kcal = Math.round(totals(entries).calories);
      return card(
        `<button class="meal-cover" data-act="add" data-v="${k}" aria-label="Chọn món cho ${title}"><img src="assets/meal_${k}.jpg" alt=""></button>
 <div class="row"><span class="slot-icon">${icon(["coffee", "sun", "moon", "apple"][i])}</span>
 <div class="grow"><h3>${title}</h3><small>${entries.length ? entries.length + " món" : "Chưa thêm món"}</small></div>
 <b class="meal-kcal">${kcal} kcal</b>${ib("add", "Thêm vào " + title, "plus", k)}</div>
 ${m.calories ? bar(kcal, m.calories, "var(--slot)") : ""}
 ${entries.map((e) => item(e.food, "edit", e.id, e.time + " · " + (e.food.byWeight ? num(e.portion * 100) + " g" : num(e.portion) + " phần") + " · " + num(e.portion * e.food.calories) + " kcal" + (e.note ? " · " + e.note : ""))).join("")}`,
        "meal " + k,
      );
    })
    .join("");
  const quick = [
    ...new Map([...db.log].reverse().map((e) => [e.food.id, e.food])).values(),
  ].slice(0, 3);
  return `<div class="split diary"><div class="stack overview">${dates()}${energy(m, g)}
 ${card(
   `<div class="row"><span class="slot-icon">${icon("droplet")}</span><div class="grow"><h3>Nước uống</h3>
 <small>${num(water())}${g.water ? " / " + num(g.water) : ""} ml</small>${g.water ? bar(water(), g.water, "#5c9ed6") : ""}</div>
 ${ib("undo", "Hoàn tác lượng nước", "rotate-ccw")}${btn("otherWater", "Thêm", "plus", "fill-water")}</div>
 ${row(btn("drink", "+ " + g.cup + " ml", "glass-water", "", g.cup), btn("drink", "+ 500 ml", "glass-water", "", 500))}`,
   "water tight",
 )}
 ${card(
   `<div class="between"><h2>Thêm nhanh</h2>${ib("repeat", "Chép từ ngày khác", "copy")}</div>
 <div class="fast">${btn("add", "Tìm món", "search", "soft") + btn("photo", "Từ ảnh", "camera", "soft") + btn("barcode", "Mã vạch", "scan-barcode", "soft")}</div>
 ${quick.map((f) => item(f)).join("")}`,
   "tight",
 )}
 ${promo()}</div>
 <div class="stack daily"><div class="between"><h2>Bữa ăn trong ngày</h2>${btn("add", "Thêm món", "plus", "glass")}</div>${meals}
 ${card(
   `<h2>Gợi ý trong ngày</h2>${suggestions()
     .map((f) => item(f))
     .join("")}${link("food", "Xem thư viện", "arrow-right")}`,
 )}
 </div></div>`;
}

function suggestions() {
  const chosen = db.slots
    .filter((s) => s.day === (new Date(date + "T12:00").getDay() || 7) && s.id)
    .map((s) => byId(s.id));
  return chosen.length
    ? chosen
    : choices(recipes, db.profile, defaultMeal()).slice(0, 3);
}
function promo() {
  return `<section class="banner stack"><div class="hero" style="background-image:url(assets/meal_lunch.jpg)"></div><div class="intro stack"><small>SMART MEAL PLANNER</small><h2>${db.slots.length ? "Thực đơn của bạn" : "Hôm nay ăn gì?"}</h2><span>${db.slots.length ? "Xem món và chi phí đi chợ." : "Chọn món theo tủ lạnh và ngân sách."}</span><div>${db.slots.length ? link("planner", "Xem thực đơn", "arrow-right", "solid") : btn("wizard", "Lập thực đơn", "chef-hat", "solid")}</div></div></section>`;
}
function segments(options, active, action) {
  return (
    '<div class="segments">' +
    Object.entries(options)
      .map(([k, label]) =>
        btn(action, label, "", String(active) === k ? "chosen" : "", k),
      )
      .join("") +
    "</div>"
  );
}
function library() {
  const groups = [...new Set(foods.map((f) => f.group))];
  return (
    header(
      "Thư viện món ăn",
      row(
        btn("photo", "Từ ảnh", "camera", "soft"),
        btn("barcode", "Mã vạch", "scan-barcode"),
        btn("create", "Tạo món", "plus", "solid"),
      ),
    ) +
    segments(
      { all: "Theo món ăn", grams: "Theo định lượng (g)" },
      filter === "grams" ? "grams" : "all",
      "filter",
    ) +
    (filter === "grams"
      ? `<div class="row"><input id="query" type="search" aria-label="Tìm nguyên liệu" placeholder="Tìm nguyên liệu…" value="${esc(query)}">${btn("cart", "Giỏ (" + cart.length + ")", "shopping-cart", "soft")}</div><section class="stack" id="results">${results()}</section>`
      : `<div class="row"><input id="query" type="search" aria-label="Tìm món" placeholder="Tìm trong 1.000 món Việt và 63 công thức…" value="${esc(query)}">${btn("usda", "USDA", "search")}</div>
 <div class="group strip">${Object.entries({
   all: "Tất cả",
   recipe: "63 công thức",
   veg: "Món chay",
   fav: "Yêu thích",
   recent: "Gần đây",
   custom: "Của tôi",
   ...Object.fromEntries(db.groups.map((g) => [g.id, g.name])),
   ...(filter === "usda" ? { usda: "USDA" } : {}),
 })
   .map(([id, label]) =>
     btn("filter", label, "", id === filter ? "chosen" : "outline", id),
   )
   .join("")}${btn("newGroup", "Nhóm", "folder-plus")}</div>
 <div class="between">${["all", "veg"].includes(filter) ? select("Nhóm món", "group", { "": "Tất cả nhóm", ...Object.fromEntries(groups.map((g) => [g, g])) }, group) : "<span></span>"}${db.groups.some((g) => g.id === filter) ? btn("deleteGroup", "Xóa nhóm", "trash-2") : ""}${row(btn("mix", "Ghép nguyên liệu", "cooking-pot"), btn("cart", "Giỏ món (" + cart.length + ")", "shopping-cart", "soft"))}</div>
 <section class="stack" id="results">${results()}</section>`)
  );
}
function results() {
  if (filter === "grams") {
    const list = ingredients.filter((f) => fold(f.name).includes(fold(query)));
    return list.length
      ? card(
          '<h2>Nguyên liệu</h2><div class="list">' +
            list.map((f) => item(f)).join("") +
            "</div>",
        )
      : empty("Không tìm thấy nguyên liệu.");
  }
  const category = db.groups.find((g) => g.id === filter);
  const list = category
    ? category.ids.map(byId).filter(Boolean)
    : {
        fav: db.fav.map(byId).filter(Boolean),
        recent: [
          ...new Map(
            [...db.log].reverse().map((e) => [e.food.id, e.food]),
          ).values(),
        ],
        custom: db.custom,
        recipe: recipes,
        veg: foods.filter((f) => f.vegetarian),
        usda: remote,
      }[filter] || [...recipes, ...db.custom, ...foods];
  const q = fold(query);
  const matches = list.filter(
    (f) =>
      (!group || f.group === group) &&
      (filter === "usda" || fold(f.name).includes(q)),
  );
  if (q && filter !== "usda")
    matches.sort((a, b) => fold(a.name).indexOf(q) - fold(b.name).indexOf(q));
  return matches.length
    ? `<small>${matches.length} món · Ảnh minh họa</small><div class="tiles">${matches
        .slice(0, limit)
        .map(
          (f) =>
            `<button class="tile card" data-act="food" data-v="${esc(f.id)}">${pic(f, true)}<b>${esc(f.name)}</b><small>${num(f.calories)} kcal · ${amount(f)} ${db.fav.includes(f.id) ? " ♥" : ""}</small></button>`,
        )
        .join(
          "",
        )}</div>${matches.length > limit ? btn("more", "Xem thêm", "plus") : ""}`
    : empty("Chưa có món phù hợp. Hãy thử tên khác hoặc tạo món mới.");
}

let focused,
  editing,
  activeBatch,
  sourceRecipe,
  originPhoto,
  photoResults = [],
  remoteFood;
const mealTime = () => new Date().toTimeString().slice(0, 5);
function mealFields(meal, time = mealTime(), note = "", d = date) {
  return `<div class="dual">${select("Bữa ăn", "meal", mealNames(), meal || defaultMeal())}${field("Ngày", "onDate", d, 'type="date" required')}${field("Giờ", "time", time, 'type="time" required')}${field("Ghi chú", "note", note, 'maxlength="150"')}</div>`;
}
function macros(f, portion) {
  return `<div class="group">${Object.entries(macro)
    .filter(([k]) => Number.isFinite(f[k]))
    .map(
      ([k, title]) =>
        `<span>${title} <b>${num(f[k] * portion)} ${unit(k)}</b></span>`,
    )
    .join("")}</div>`;
}
function portionValue() {
  const field = $("#portion");
  return Number(field.value) / (field.dataset.grams ? 100 : 1);
}
function details(f, e = null, slot = null, fromPhoto = "") {
  if (!f) return notify("Không tìm thấy món.");
  focused = f;
  editing = e;
  originPhoto = fromPhoto || e?.photo || "";
  activeBatch = null;
  const portion = e?.portion ?? 1,
    scale = slot ? servings(db.profile) : 1;
  const lines = (f.ingredients || []).map((i) =>
    typeof i === "string"
      ? esc(i)
      : esc(i.name) + " · " + num(i.amountPerAdult * scale) + " " + esc(i.unit),
  );
  modal(
    f.name,
    `${originPhoto ? '<img class="photo" src="' + esc(originPhoto) + '" alt="Ảnh đã chọn">' : pic(f, true)}
 <div class="between"><small>${amount(f)} · ${f.prepMinutes != null ? f.prepMinutes + f.cookMinutes + " phút · " + money(shopping([f], db.profile).net) + " cho cả nhà" : esc(f.group || "Món cá nhân")}</small>${row(ib("fav", db.fav.includes(f.id) ? "Bỏ yêu thích" : "Yêu thích", db.fav.includes(f.id) ? "check" : "heart"), ib("member", "Lưu vào nhóm", "folder-plus"))}</div>
 ${f.description ? "<p>" + esc(f.description) + "</p>" : ""}
 ${lines.length ? `<details><summary>Nguyên liệu (${lines.length})${slot ? " · " + num(scale) + " phần" : " / phần"}</summary><ul>${lines.map((l) => "<li>" + l + "</li>").join("")}</ul>${btn("suggestPantry", "Chọn nguyên liệu đang có", "refrigerator", "soft")}</details>` : ""}
 ${f.steps ? `<details><summary>Cách làm · ${f.requiredAppliances.map((k) => options.Appliance[k]).join(", ")}</summary><ol>${f.steps.map((l) => "<li>" + esc(l) + "</li>").join("")}</ol></details>` : ""}
 ${f.allergens?.length ? "<small>Thành phần cần lưu ý: " + f.allergens.map((k) => options.Allergen[k]).join(", ") + "</small>" : ""}
 <div class="dual">${f.byWeight ? field("Khối lượng (g)", "portion", Math.round(portion * 100), 'type="number" min="1" max="10000" data-grams="true" required') : number("Số phần", "portion", portion, 0.01, 100, 0.01)}<div id="energy">${metric("Năng lượng", num(f.calories * portion) + " kcal")}</div></div>
 <div id="macros">${macros(f, portion)}</div>${mealFields(e?.meal || slot?.meal || selectedMeal, e?.time, e?.note, e?.date || date)}
 ${db.custom.includes(f) ? btn("deleteCustom", "Xóa món cá nhân", "trash-2", "danger") : ""}`,
    (e
      ? btn("deleteEntry", "Xóa", "trash-2", "danger")
      : btn("basket", "Thêm vào giỏ", "shopping-cart")) +
      btn("log", e ? "Lưu thay đổi" : "Ghi nhật ký", "check", "solid"),
  );
}
function record() {
  if (!valid()) return;
  const list = activeBatch || [
    { food: focused, portion: portionValue(), photo: originPhoto },
  ];
  if (!list.length) return;
  date = $("#onDate").value;
  for (const rec of list) {
    const entry = {
      ...rec,
      date,
      time: $("#time").value,
      note: $("#note").value,
      meal: $("#meal").value,
      id: editing?.id || uid(),
    };
    if (editing) db.log[db.log.findIndex((x) => x.id === editing.id)] = entry;
    else db.log.push(entry);
  }
  if (activeBatch) cart = [];
  photo = "";
  selectedMeal = null;
  dialog.close();
  navigate("today");
  if (persist()) notify("Đã ghi vào nhật ký ngày " + fmt(date), "today");
}
function showCart() {
  activeBatch = cart;
  editing = null;
  modal(
    "Giỏ món",
    cart.length
      ? cart
          .map(
            (x, i) =>
              `<div class="row">${pic(x.food)}<span class="grow">${esc(x.food.name)}<br><small>${x.food.byWeight ? num(x.portion * 100) + " g" : num(x.portion) + " phần"}</small></span>${ib("removeCart", "Bỏ món", "trash-2", i)}</div>`,
          )
          .join("") +
          metric("Tổng", num(totals(cart).calories) + " kcal") +
          mealFields(selectedMeal)
      : empty("Chọn món rồi nhấn “Thêm vào giỏ”."),
    cart.length
      ? btn("close", "Thêm món khác") +
          btn("log", "Ghi cả giỏ", "check", "solid")
      : "",
  );
}
function create() {
  const labelControls =
    row(
      btn("capture", "Chụp nhãn", "camera", "soft", "label"),
      btn("upload", "Chọn ảnh nhãn", "image", "outline", "label"),
    ) +
    '<input hidden type="file" accept="image/*" id="file" data-kind="label"><div id="scan" role="status"></div>';
  modal(
    "Thêm món riêng",
    labelControls +
      field("Tên món", "name", "", 'maxlength="90" required') +
      `<div class="dual">${number("Khối lượng (g)", "grams", 100, 1)}${number("Năng lượng (kcal)", "kcal", 0)}${Object.entries(
        macro,
      )
        .map(([k, l]) =>
          number(l + " (" + unit(k) + ")", k, 0, 0, 100000, 0.01),
        )
        .join("")}</div>`,
    btn("saveFood", "Lưu món", "check", "solid"),
  );
}
function saveCustom(f) {
  if (!f.name.trim()) return notify("Nhập tên món trước khi lưu.");
  f.id = uid();
  db.custom.unshift(f);
  persist();
  filter = "custom";
  group = query = "";
  render();
  details(f);
}
function builder() {
  const total = totals(mix);
  modal(
    "Tạo công thức",
    field("Tên công thức", "mixName", mixName, 'maxlength="90" required') +
      number("Chia thành số phần", "mixCount", mixServings, 1, 100) +
      select(
        "Nguyên liệu",
        "ingredient",
        Object.fromEntries(ingredients.map((f, i) => [i, f.name])),
        0,
      ) +
      number("Khối lượng (g)", "grams", 100, 1) +
      btn("mixAdd", "Thêm nguyên liệu", "plus", "soft") +
      mix
        .map(
          ({ food, portion }, i) =>
            `<div class="between">${esc(food.name)} · ${num(portion * 100)} g ${ib("mixRemove", "Bỏ", "minus", i)}</div>`,
        )
        .join("") +
      metric("Cả công thức", num(total.calories) + " kcal"),
    btn("mixSave", "Lưu công thức", "check", "solid"),
  );
}
function remember(f) {
  if (!byLocal(f.id) && !db.saved.some((i) => i.id === f.id)) db.saved.push(f);
}
const byLocal = (id) =>
  [...recipes, ...foods, ...db.custom].some((f) => f.id === id);
function suggest(f) {
  const tags = new Set(f.ingredientTags || []);
  const alias = {
    chicken: ["ức gà", "đùi gà"],
    pork: ["thịt lợn", "thịt nạc"],
    tofu: ["đậu phụ"],
    rice: ["cơm trắng", "gạo tẻ"],
    cucumber: ["dưa chuột"],
    broccoli: ["súp lơ xanh"],
    rice_noodle: ["phở", "bún"],
  };
  for (const s of f.ingredients || []) {
    if (typeof s !== "string") {
      tags.add(s.tag);
      continue;
    }
    const line = " " + s.toLowerCase().split("(")[0].trim() + " ";
    for (const [k, label] of Object.entries(options.PantryIngredient)) {
      if (k === "fish" && !line.startsWith(" cá ")) continue;
      if (
        line.includes(" chay ") &&
        ["fish", "chicken", "pork", "beef", "shrimp"].includes(k)
      )
        continue;
      if (
        [
          label.split(" /")[0].split(" (")[0].toLowerCase(),
          ...(alias[k] || []),
        ].some((n) => line.includes(" " + n + " "))
      )
        tags.add(k);
    }
  }
  return [...tags];
}
function settings() {
  modal(
    "Mục tiêu và nhắc bữa",
    `<p class="muted">Nhập mục tiêu cá nhân của bạn. Để 0 nếu chỉ muốn theo dõi.</p><div class="dual">${Object.entries(
      {
        calories: "Năng lượng (kcal)",
        water: "Nước (ml)",
        protein: "Đạm (g)",
        carbs: "Tinh bột (g)",
        fat: "Chất béo (g)",
        cup: "Cỡ ly (ml)",
      },
    )
      .map(([k, v]) => number(v, k, db.goals[k], k === "cup" ? 1 : 0))
      .join("")}</div>
 <h3>Nhắc giờ ăn khi trang đang mở</h3><div class="dual">${Object.entries(
   mealNames(),
 )
   .map(([k, v]) => field(v, k, db.times[k] || "", 'type="time"'))
   .join("")}</div>
 <small>Xóa giờ để tắt nhắc bữa. Không đồng bộ với tài khoản trên điện thoại.</small>
 ${field("Máy chủ USDA của nhóm (không nhập API key)", "proxy", db.proxy || config.proxy, 'type="url" placeholder="https://…"')}
 ${row(btn("exportLog", "Xuất nhật ký", "download"), btn("reset", "Xóa dữ liệu web", "trash-2", "danger"))}`,
    btn("saveSettings", "Lưu cài đặt", "check", "solid"),
  );
}
const titles = [
  "Bạn nấu cho ai?",
  "Nấu vào lúc nào?",
  "Bạn thích bữa ăn nào?",
  "Chế độ ăn của bạn?",
  "Bếp có thiết bị gì?",
  "Cần tránh món nào?",
  "Tủ lạnh có gì?",
  "Ngân sách đi chợ?",
];
const symbols = [
  "users",
  "calendar-days",
  "utensils",
  "leaf",
  "cooking-pot",
  "wheat-off",
  "refrigerator",
  "wallet",
];
const pictos = {
  traditional_market: "shopping-basket",
  supermarket: "shopping-cart",
  organic_market: "leaf",
  convenience_store: "store",
  stove: "flame",
  rice_cooker: "cooking-pot",
  microwave: "microwave",
  oven: "pizza",
  blender: "cup-soda",
  air_fryer: "wind",
  no_cook: "salad",
  none: "scale",
  vegetarian: "leaf",
  vegan: "vegan",
  eat_clean: "salad",
  mediterranean: "fish",
  low_carb: "wheat-off",
  keto: "beef",
  glp1: "heart",
  seafood: "fish",
  shellfish: "fish",
  peanut: "cookie",
  gluten: "wheat-off",
  egg: "egg",
  dairy: "milk",
  soy: "leaf",
  sesame: "salad",
};
const vibeTile = {
  family: 2,
  quick_easy: 16,
  fresh: 59,
  budget: 7,
  high_protein: 22,
  comfort: 11,
};
function opts(key, entries = options[key], compact = false) {
  return `<div class="${compact ? "group" : "dual"}">${Object.entries(entries)
    .map(([k, title]) => {
      const v = key === "days" ? +k : k;
      const on = key === "Diet" ? draft[key] === v : draft[key].includes(v);
      const image =
        key === "Vibe"
          ? pic(recipes[vibeTile[k]])
          : key === "MealType"
            ? `<img alt="" class="thumb" src="assets/meal_${k}.jpg">`
            : compact
              ? ""
              : icon(pictos[k] || "leaf");
      return `<button type="button" data-act="pick" data-v="${key}:${k}" aria-pressed="${on}" class="option ${on ? "active" : ""}">${image}${esc(title)}${on ? icon("check") : ""}</button>`;
    })
    .join("")}</div>`;
}
let highlights = [],
  standalone = false;
function wizard() {
  const pantry = step === 6 ? "PantryIngredient" : "DislikeIngredient";
  const body = [
    () =>
      `<div class="dual">${number("Người lớn", "adults", draft.adults, 1, 40)}${number("Trẻ em", "children", draft.children, 0, 40)}</div><h3>Nơi mua sắm</h3>${opts("ShoppingChannel")}`,
    () =>
      opts("MealType") +
      "<h3>Ngày trong tuần</h3>" +
      opts("days", dayNames, true),
    () => opts("Vibe"),
    () =>
      opts("Diet") +
      number(
        "Mục tiêu cá nhân (kcal/ngày, 0 để bỏ qua)",
        "target",
        draft.target,
      ),
    () => opts("Appliance"),
    () =>
      opts("Allergen") +
      "<small>Bộ lọc dựa trên dữ liệu công thức. Luôn kiểm tra thành phần thực tế khi có dị ứng.</small><h3>Không thích</h3>",
    () =>
      "<small>Chọn nguyên liệu đã có đủ cho kế hoạch. App sẽ trừ chi phí ước tính khi lập danh sách.</small>",
    () =>
      number("Tổng ngân sách (đồng)", "budget", draft.budget, 0, 1000000000) +
      row(
        ...[150000, 350000, 500000, 1000000].map((v) =>
          btn("price", money(v), "", "outline", v),
        ),
      ) +
      `<div class="card stack"><b>${draft.adults} người lớn · ${draft.children} trẻ em</b>${draft.days.length} ngày · ${draft.MealType.length} bữa/ngày · ${draft.PantryIngredient.length} nguyên liệu có sẵn</div>`,
  ][step]();
  const tags = [5, 6].includes(step)
    ? `${step === 6 && highlights.length ? "<h3>Gợi ý từ món vừa chọn</h3>" + opts(pantry, Object.fromEntries(highlights.map((k) => [k, options[pantry][k]])), true) : ""}<input type="search" id="tagSearch" placeholder="Tìm nguyên liệu" aria-label="Tìm nguyên liệu"><div id="tagList">${opts(pantry, options[pantry], true)}</div>`
    : "";
  modal(
    standalone ? "Tủ lạnh" : `Bước ${step + 1} / 8`,
    (standalone
      ? ""
      : `<div class="between strip">${symbols.map((i, n) => `<button title="${titles[n]}" aria-label="${titles[n]}" class="round ${n === step ? "chosen" : ""}" data-act="jump" data-v="${n}">${icon(i)}</button>`).join("")}</div><h2>${titles[step]}</h2>`) +
      body +
      tags,
    standalone
      ? btn("pantrySave", "Lưu tủ lạnh", "check", "solid")
      : (step
          ? btn("jump", "Quay lại", "chevron-left", "", step - 1)
          : "<span></span>") +
          btn(
            "jump",
            step === 7 ? "Tạo thực đơn" : "Tiếp theo",
            "arrow-right",
            "solid",
            step + 1,
          ),
  );
}
function startWizard(part = false, tags = []) {
  draft = structuredClone(db.profile);
  step = part ? 6 : 0;
  standalone = part;
  highlights = tags;
  wizard();
}
function advance(n) {
  if (!valid()) return;
  for (const k of ["children", "adults", "target", "budget"])
    if ($("#" + k)) draft[k] = +$("#" + k).value;
  if (!draft.ShoppingChannel.length && step === 0)
    return notify("Chọn nơi mua sắm.");
  if (step === 1 && (!draft.MealType.length || !draft.days.length))
    return notify("Chọn ngày và bữa ăn.");
  if (n < 8) {
    step = n;
    wizard();
    return;
  }
  const next = plan(recipes, draft);
  if (!next.some((s) => s.id))
    return notify(
      "Không có món phù hợp. Kiểm tra thiết bị, ngày và bữa đã chọn.",
    );
  db.profile = draft;
  db.slots = next;
  db.checked = [];
  activeDay = 0;
  persist();
  navigate("planner");
}

const planned = () => db.slots.filter((s) => s.id).map((s) => byId(s.id));
const basket = () => shopping(planned(), db.profile);
function updateBasket(change) {
  const bought = new Map(
    basket()
      .items.filter((i) => !i.owned && db.checked.includes(i.key))
      .map((i) => [i.key, i.amount]),
  );
  change();
  db.checked = basket()
    .items.filter((i) => !i.owned && bought.get(i.key) >= i.amount)
    .map((i) => i.key);
}
function estimate() {
  const { net, saved, gross } = basket(),
    budget = db.profile.budget;
  return `<div class="banner stack tight"><div class="between"><span>Dự chi · ${planned().length} bữa</span>${btn("cost", "Chi tiết", "chevron-right", "soft")}</div><h2>${money(net)} ${budget ? "<small>/ " + money(budget) + "</small>" : ""}</h2>${budget ? bar(net, budget, "#65c890") : ""}${budget && budget < net ? "<b>Vượt ngân sách " + money(net - budget) + "</b>" : ""}<span>${icon("wallet")} Tiết kiệm ${money(saved)} từ tủ lạnh (${gross ? num((saved * 100) / gross) : 0}%)</span></div>`;
}
function menu() {
  const p = db.profile;
  const head = header(
    "Thực đơn thông minh",
    row(
      btn(
        "pantry",
        "Tủ lạnh (" + p.PantryIngredient.length + ")",
        "refrigerator",
        "soft",
      ),
      btn(
        "wizard",
        db.slots.length ? "Chỉnh sở thích" : "Lập thực đơn",
        "sliders-horizontal",
        "solid",
      ),
    ),
  );
  if (!db.slots.length)
    return (
      head +
      promo() +
      `<div class="between"><h2>Khám phá công thức</h2>${link("food", "Thư viện món ăn", "arrow-right")}</div><div class="trio">${[0, 16, 22, 7, 10, 59].map((i) => '<div class="card">' + item(recipes[i]) + "</div>").join("")}</div>`
    );
  const days = Object.keys(dayNames).filter((k) => p.days.includes(+k));
  return (
    head +
    `<div class="split"><div class="stack"><div class="group strip">${[0, ...days.map(Number)].map((n) => btn("day", n ? (n === 7 ? "CN" : "T" + (n + 1)) : "Tất cả", "", n === activeDay ? "chosen" : "outline", n)).join("")}</div>${days
      .filter((k) => !activeDay || +k === activeDay)
      .map((k) => {
        const slots = db.slots.filter((s) => s.day === +k);
        return (
          "<h2>" +
          dayNames[k] +
          "</h2>" +
          slots
            .map((s) => {
              const i = db.slots.indexOf(s),
                r = byId(s.id);
              if (!r)
                return empty(
                  mealNames()[s.meal] +
                    " · Chưa có công thức phù hợp với bộ lọc.",
                );
              return card(
                `<div class="between"><b>${mealNames()[s.meal]}</b>${money(shopping([r], p).net)}</div>${item(r, "slot", i, r.cookMinutes + r.prepMinutes + " phút · " + r.calories + " kcal / phần")}<hr><div class="between">${btn("swap", "Đổi món", "refresh-cw", "", i)}${btn("slot", "Ghi nhật ký", "plus", "soft", i)}</div>`,
                "tight",
              );
            })
            .join("")
        );
      })
      .join(
        "",
      )}</div><aside class="stack">${estimate()}${link("shop", "Danh sách đi chợ", "shopping-basket", "solid")}${card(`<h2>${icon("refrigerator")} Tủ lạnh</h2><p>${p.PantryIngredient.map((t) => options.PantryIngredient[t]).join(", ") || "Chưa chọn nguyên liệu."}</p>${btn("pantry", "Cập nhật", "pencil")}<small>${p.adults} người lớn · ${p.children} trẻ em · ${options.Diet[p.Diet]}</small>`)}${btn("print", "In / Lưu PDF", "printer")}</aside></div>`
  );
}
function grocery() {
  const { items, net } = basket();
  const need = items.filter((i) => !i.owned),
    owned = items.filter((i) => i.owned);
  const section = (title, values) =>
    card(
      `<h2>${title} (${values.length})</h2><div class="list">${values.map((x) => `<label class="tick">${x.owned ? icon("check") : `<input type="checkbox" data-check="${esc(x.key)}" ${db.checked.includes(x.key) ? "checked" : ""}>`}<span class="grow">${esc(x.name)}<br><small>${num(x.amount)} ${esc(x.unit)}</small></span>${money(x.cost)}</label>`).join("") || empty("Không có nguyên liệu.")}</div>`,
    );
  return (
    header(
      "Danh sách đi chợ",
      row(
        btn("pantry", "Tủ lạnh", "refrigerator"),
        link("planner", "Thực đơn", "calendar-days"),
      ),
    ) +
    (!db.slots.length
      ? promo()
      : `<div class="split"><div class="stack">${section("Cần mua", need)}${section("Có sẵn trong bếp", owned)}</div><aside class="stack">${estimate()}${card(`<div class="between"><b>Đã mua ${need.filter((i) => db.checked.includes(i.key)).length} / ${need.length}</b>${btn("uncheck", "Bỏ tích", "rotate-ccw", "")}</div>${row(btn("share", "Chia sẻ", "share-2", "solid"), btn("csv", "Xuất CSV", "download"), btn("print", "In", "printer"))}<small>Giá ước tính theo nơi mua. Đánh dấu đã mua không thay đổi tổng dự chi ${money(net)}.</small>`)}</aside></div>`)
  );
}
function download(name, rows) {
  const a = document.createElement("a");
  a.href = URL.createObjectURL(
    new Blob([csv(rows)], { type: "text/csv;charset=utf-8" }),
  );
  a.download = name + ".csv";
  a.click();
  setTimeout(() => URL.revokeObjectURL(a.href), 1000);
}
async function share() {
  const { items, net, saved } = basket();
  const text = [
    "HealthFlow — Danh sách đi chợ",
    ...items
      .filter((i) => !i.owned)
      .map(
        (i) =>
          (db.checked.includes(i.key) ? "☑ " : "☐ ") +
          i.name +
          " · " +
          num(i.amount) +
          " " +
          i.unit +
          " · " +
          money(i.cost),
      ),
    "Dự chi " + money(net) + " · Tiết kiệm " + money(saved),
  ].join("\n");
  try {
    if (navigator.share) await navigator.share({ text });
    else {
      await navigator.clipboard.writeText(text);
      notify("Đã sao chép danh sách.");
    }
  } catch (e) {
    if (e.name !== "AbortError")
      modal(
        "Sao chép danh sách",
        `<textarea rows="10" readonly>${esc(text)}</textarea>`,
      );
  }
}
function stats() {
  const days = Array.from({ length: period }, (_, i) =>
    shift(date, i + 1 - period),
  );
  const logs = days.flatMap(dayLog),
    all = totals(logs),
    tracked = days.filter((d) => dayLog(d).length).length;
  const chart = (label, values, suffix) =>
    card(
      `<h2>${label}</h2><div class="chart">${values.map((x, i) => `<button data-act="showDay" data-v="${days[i]}" title="${fmt(days[i])} · ${num(x)} ${suffix}">${period <= 7 ? Math.round(x) : ""}<i style="height:${(130 * x) / Math.max(1, ...values)}px"></i>${days[i].slice(-2)}</button>`).join("")}</div>`,
    );
  return (
    header("Thống kê", dates()) +
    segments(
      { 1: "Ngày", 7: "Tuần", 14: "14 ngày", 30: "30 ngày" },
      period,
      "period",
    ) +
    row(
      btn("exportLog", "Xuất nhật ký", "download"),
      btn("print", "In / PDF", "printer"),
    ) +
    `<small>${period === 1 ? fmt(date) : fmt(days[0]) + " – " + fmt(date) + " · Đã ghi món trong " + tracked + " ngày"}</small><div class="dual report">${chart(
      "Năng lượng (kcal)",
      days.map((d) => totals(dayLog(d)).calories),
      "kcal",
    )}${chart("Nước (ml)", days.map(water), "ml")}${card(`<h2>Trung bình ngày có ghi món</h2>${metric("Năng lượng", Math.round(all.calories / (tracked || 1)) + " kcal")}${macros(all, 1 / (tracked || 1))}`)}${card(
      "<h2>Tổng theo bữa</h2>" +
        Object.entries(mealNames())
          .map(([k, label]) => {
            const value = totals(logs.filter((x) => x.meal === k)).calories;
            return `<div><div class="between">${label}<b>${num(value)} kcal</b></div>${bar(value, all.calories)}</div>`;
          })
          .join(""),
    )}</div>`
  );
}
function scanPanel(kind) {
  const isFood = kind === "photo";
  modal(
    isFood ? "Món ăn từ ảnh" : "Quét mã vạch",
    `<p>${isFood ? "Chụp rõ một món. AI gợi ý tối đa ba tên trong 30 món Việt ngay trên thiết bị." : "Chụp rõ mã vạch hoặc nhập dãy số để tra cứu Open Food Facts."}</p>
 ${row(btn("capture", "Chụp ảnh", "camera", "solid", kind), btn("upload", "Chọn ảnh", "image", "soft", kind))}
 <input hidden type="file" accept="image/*" id="file" data-kind="${kind}">
 <div id="scan" class="stack"></div>
 ${isFood ? field("Tìm món hoặc sửa tên", "photoQuery") + '<div id="photoFoods"></div>' : field("Mã vạch", "code", "", 'inputmode="numeric" maxlength="14"') + btn("lookup", "Tra sản phẩm", "search")}
 ${
   isFood
     ? '<div class="dual">' +
       db.log
         .filter((e) => e.photo)
         .slice(-6)
         .reverse()
         .map(
           (e) =>
             `<button class="tile" data-act="repeatPhoto" data-v="${e.id}"><img alt="" class="thumb wide" src="${e.photo}">${esc(e.food.name)}</button>`,
         )
         .join("") +
       "</div>"
     : ""
 }`,
  );
}
function photoSearch() {
  const q = fold($("#photoQuery").value);
  const matches = q
    ? foods
        .filter((f) => fold(f.name).includes(q))
        .sort(
          (a, b) =>
            Number(a.vegetarian) - Number(b.vegetarian) ||
            a.name.length - b.name.length,
        )
    : [];
  $("#photoFoods").innerHTML =
    matches
      .slice(0, 16)
      .map((f) => item(f, "photoSelect"))
      .join("") ||
    (q ? empty("Thử từ khóa khác hoặc tìm trong thư viện.") : "");
}
async function scan(file, kind) {
  if (!file) return;
  const dest = $("#scan"),
    seq = ++request;
  dest.textContent = "Đang xử lý ảnh…";
  try {
    if (kind === "label") {
      const { readLabel } = await import("./label.js");
      const values = await readLabel(file);
      if (!dest.isConnected || seq !== request) return;
      for (const [key, value] of Object.entries(values))
        $("#" + key).value = value;
      dest.textContent = Object.keys(values).length
        ? "Hãy đối chiếu số liệu và khối lượng với cột đầu tiên trên nhãn trước khi lưu."
        : "Chưa đọc được số liệu. Thử ảnh rõ hơn hoặc nhập tay.";
      return;
    }
    const { readPhoto } = await import("./recognition.js");
    const result = await readPhoto(file, kind);
    if (!dest.isConnected || seq !== request) return;
    if (kind === "barcode") {
      $("#code").value = result;
      dest.textContent = "Đã đọc mã. Nhấn Tra sản phẩm để kiểm tra.";
      return;
    }
    photo = result.preview;
    photoResults = result.predictions;
    const confident =
      photoResults[0].score >= 0.55 &&
      photoResults[0].score - (photoResults[1]?.score || 0) >= 0.15;
    dest.innerHTML = `<img class="photo" alt="Ảnh vừa chọn" src="${photo}"><b>${confident ? "Gợi ý món Việt" : "AI chưa chắc chắn, hãy kiểm tra lại"}</b>${row(...photoResults.map((x) => btn("guess", x.name, "", "soft", x.name)))}<small>Ảnh thu nhỏ chỉ được lưu tại đây khi bạn ghi nhật ký.</small>`;
    if (confident) {
      $("#photoQuery").value =
        photoResults[0].name === "Cá kho tộ" ? "kho tộ" : photoResults[0].name;
      photoSearch();
    }
  } catch (e) {
    if (seq === request)
      dest.textContent = "Không đọc được ảnh. Hãy chụp lại hoặc nhập tay.";
    console.warn(e.message);
  }
}
async function lookup() {
  const code = $("#code").value.trim();
  if (!/^(\d{8}|\d{12,14})$/.test(code))
    return notify("Kiểm tra dãy số dưới mã vạch.");
  const dest = $("#scan");
  dest.textContent = "Đang tra Open Food Facts…";
  try {
    const res = await fetch(
      "https://world.openfoodfacts.org/api/v2/product/" +
        code +
        ".json?fields=product_name,nutriments",
      { signal: AbortSignal.timeout(14000) },
    );
    const { product } = await res.json();
    const v = product.nutriments;
    if (!Number.isFinite(v["energy-kcal_100g"])) throw Error();
    const f = {
      id: "off-" + code,
      name: product.product_name || code,
      servingGrams: 100,
      group: "Open Food Facts",
      calories: v["energy-kcal_100g"],
      protein: +v.proteins_100g || 0,
      carbs: +v.carbohydrates_100g || 0,
      fat: +v.fat_100g || 0,
    };
    if (dest.isConnected) {
      remote = [f];
      details(f);
    }
  } catch {
    dest.textContent =
      "Không có dữ liệu sản phẩm hoặc mất kết nối. Bạn có thể tạo món riêng.";
  }
}
async function usda() {
  const base = db.proxy || config.proxy;
  if (!base)
    return modal(
      "Tra cứu USDA",
      "Cần địa chỉ Backend Proxy của nhóm để tra cứu quốc tế. Thư viện món Việt vẫn dùng được.",
      btn("settings", "Cấu hình máy chủ", "settings-2"),
    );
  if (query.trim().length < 2)
    return notify("Nhập tên món bằng tiếng Anh vào ô tìm kiếm.");
  const q = query;
  notify("Đang tra cứu USDA…");
  try {
    const res = await fetch(
      base +
        "/api/v1/usda/foods/search?query=" +
        encodeURIComponent(q) +
        "&pageSize=25",
      { signal: AbortSignal.timeout(15000) },
    );
    if (!res.ok) throw Error();
    const json = await res.json();
    if (tab !== "food" || query !== q) return;
    remote = json.foods.flatMap((f) => {
      const n = Object.fromEntries(
          f.foodNutrients.map((x) => [x.nutrientId, x.value]),
        ),
        calories = n[1008] ?? n[2047] ?? n[2048];
      return Number.isFinite(calories)
        ? [
            {
              id: "usda-" + Number(f.fdcId),
              name: String(f.description),
              group: "USDA",
              servingGrams: 100,
              calories,
              protein: +n[1003] || 0,
              carbs: +n[1005] || 0,
              fat: +n[1004] || 0,
            },
          ]
        : [];
    });
    filter = "usda";
    group = "";
    render();
    notify("Tìm thấy " + remote.length + " món.");
  } catch {
    notify("Không kết nối được USDA. Kiểm tra địa chỉ proxy và cấu hình CORS.");
  }
}

function filters(id) {
  filter = id;
  query = "";
  group = "";
  limit = 24;
  navigate("food");
}
function copyDay() {
  const entries = dayLog($("#copyDate").value).filter(
    (e) => !$("#copyMeal").value || e.meal === $("#copyMeal").value,
  );
  if (!entries.length) return notify("Không có bữa nào phù hợp.");
  db.log.push(...entries.map((e) => ({ ...e, date, id: uid() })));
  done("Đã chép " + entries.length + " món.");
}
function toggle(list, v) {
  const i = list.indexOf(v);
  if (i < 0) list.push(v);
  else list.splice(i, 1);
}
function settingsSave() {
  if (!valid()) return;
  const proxy = $("#proxy").value.trim().replace(/\/$/, "");
  if (
    proxy &&
    !/^https:\/\/[a-z0-9.-]+(:\d+)?$/i.test(proxy) &&
    !/^http:\/\/(localhost|127\.0\.0\.1):\d+$/.test(proxy)
  )
    return notify("Chỉ nhập địa chỉ gốc HTTPS của máy chủ.");
  db.proxy = proxy;
  for (const k of Object.keys(db.goals)) db.goals[k] = +$("#" + k).value;
  for (const k of Object.keys(mealNames())) db.times[k] = $("#" + k).value;
  done("Đã cập nhật cài đặt.");
}
function membership() {
  modal(
    "Nhóm món ăn",
    db.groups
      .map((g) =>
        btn(
          "membership",
          g.name,
          g.ids.includes(focused.id) ? "check" : "plus",
          "outline",
          g.id,
        ),
      )
      .join("") + btn("newGroup", "Tạo nhóm", "folder-plus", "soft", "include"),
    btn("backFood", "Xong", "check", "solid"),
  );
}
function backFood() {
  details(focused, editing, null, originPhoto);
}
async function act(a, v, el) {
  const i = +v,
    slot = db.slots[i];
  switch (a) {
    case "close":
      dialog.close();
      break;
    case "theme": {
      const root = document.documentElement;
      root.dataset.bsTheme = root.dataset.bsTheme === "dark" ? "light" : "dark";
      render();
      localStorage.setItem("healthflow_portal_theme", root.dataset.bsTheme);
      break;
    }
    case "settings":
      settings();
      break;
    case "saveSettings":
      settingsSave();
      break;
    case "reset":
      if (
        confirm(
          "Xóa toàn bộ nhật ký, thực đơn và món riêng trên trình duyệt này?",
        )
      ) {
        localStorage.removeItem(key);
        location.reload();
      }
      break;
    case "today":
      date = today();
      render();
      break;
    case "prev":
    case "next":
      date = shift(date, a === "next" ? 1 : -1);
      render();
      break;
    case "add":
      selectedMeal = v || defaultMeal();
      filters("all");
      break;
    case "food":
      details(byId(v) || db.log.find((e) => e.food.id === v)?.food);
      break;
    case "edit": {
      const e = db.log.find((x) => x.id === v);
      details(e.food, e);
      break;
    }
    case "repeat":
      modal(
        "Chép bữa ăn vào " + fmt(date),
        field(
          "Chọn ngày nguồn",
          "copyDate",
          shift(date, -1),
          'type="date" required',
        ) +
          select(
            "Bữa cần chép",
            "copyMeal",
            { "": "Cả ngày", ...mealNames() },
            "",
          ),
        btn("copyDay", "Chép bữa", "copy", "solid"),
      );
      break;
    case "copyDay":
      copyDay();
      break;
    case "deleteEntry":
      if (confirm("Xóa món này khỏi nhật ký?")) {
        db.log = db.log.filter((x) => x.id !== editing.id);
        done();
      }
      break;
    case "otherWater":
      modal(
        "Thêm nước uống",
        number("Thể tích (ml)", "ml", db.goals.cup, 1, 10000),
        btn("drink", "Thêm", "plus", "solid"),
      );
      break;
    case "drink":
      if (v || valid()) {
        (db.water[date] ??= []).push(i || +$("#ml").value);
        done();
        animate($(".water .slot-icon"), [
          { transform: "scale(.8)" },
          { transform: "scale(1.15)" },
          { transform: "none" },
        ]);
      }
      break;
    case "undo":
      if (!db.water[date]?.length) return notify("Chưa có lần uống nào.");
      db.water[date].pop();
      done();
      break;
    case "filter":
      filters(v);
      break;
    case "more":
      limit += 24;
      $("#results").innerHTML = results();
      break;
    case "fav":
      remember(focused);
      toggle(db.fav, focused.id);
      persist();
      el.innerHTML = icon(db.fav.includes(focused.id) ? "check" : "heart");
      el.title = el.ariaLabel = db.fav.includes(focused.id)
        ? "Bỏ yêu thích"
        : "Yêu thích";
      render();
      break;
    case "newGroup":
      modal(
        "Tạo nhóm món",
        field("Tên nhóm", "groupName", "", 'required maxlength="60"'),
        btn("saveGroup", "Tạo nhóm", "plus", "solid", v),
      );
      break;
    case "saveGroup": {
      const name = $("#groupName").value.trim();
      if (!name) return notify("Nhập tên nhóm.");
      if (v) remember(focused);
      db.groups.push({ name, id: uid(), ids: v ? [focused.id] : [] });
      done("Đã tạo nhóm.");
      break;
    }
    case "deleteGroup":
      if (confirm("Xóa nhóm này? Các món đã ghi vẫn được giữ.")) {
        db.groups = db.groups.filter((g) => g.id !== filter);
        filter = "all";
        done();
      }
      break;
    case "member":
      membership();
      break;
    case "membership":
      remember(focused);
      toggle(db.groups.find((g) => g.id === v).ids, focused.id);
      persist();
      membership();
      render();
      break;
    case "backFood":
      backFood();
      break;
    case "basket":
      if (valid()) {
        cart.push({
          food: focused,
          portion: portionValue(),
          photo: originPhoto,
        });
        dialog.close();
        navigate("food");
        notify("Đã thêm vào giỏ món.");
      }
      break;
    case "cart":
      showCart();
      break;
    case "removeCart":
      cart.splice(i, 1);
      showCart();
      break;
    case "log":
      record();
      break;
    case "create":
      create();
      break;
    case "saveFood":
      if (valid())
        saveCustom({
          name: $("#name").value.trim(),
          servingGrams: +$("#grams").value,
          calories: +$("#kcal").value,
          ...Object.fromEntries(
            Object.keys(macro).map((k) => [k, +$("#" + k).value]),
          ),
        });
      break;
    case "deleteCustom":
      if (confirm("Xóa món riêng khỏi thư viện?")) {
        db.custom = db.custom.filter((f) => f.id !== focused.id);
        db.fav = db.fav.filter((x) => x !== focused.id);
        for (const g of db.groups)
          g.ids = g.ids.filter((x) => x !== focused.id);
        done();
      }
      break;
    case "mix":
      mix = [];
      mixName = "";
      mixServings = 1;
      builder();
      break;
    case "mixAdd":
    case "mixRemove":
    case "mixSave":
      mixName = $("#mixName").value;
      mixServings = +$("#mixCount").value;
      if (a === "mixAdd") {
        if (!$("#grams").reportValidity()) return;
        mix.push({
          food: ingredients[$("#ingredient").value],
          portion: +$("#grams").value / 100,
        });
      }
      if (a === "mixRemove") mix.splice(i, 1);
      if (a === "mixSave") {
        if (!valid()) return;
        if (!mix.length) return notify("Chọn ít nhất một nguyên liệu.");
        const m = totals(mix);
        for (const k in m) m[k] /= mixServings;
        saveCustom({
          name: mixName,
          ...m,
          ingredients: mix.map(
            (x) =>
              x.food.name + " (" + num((x.portion * 100) / mixServings) + "g)",
          ),
        });
        return;
      }
      builder();
      break;
    case "wizard":
      startWizard();
      break;
    case "suggestPantry":
      startWizard(true, suggest(focused));
      break;
    case "pantry":
      startWizard(true);
      break;
    case "pantrySave":
      updateBasket(() => {
        db.profile.PantryIngredient = draft.PantryIngredient;
      });
      done("Đã cập nhật tủ lạnh và chi phí.");
      break;
    case "jump":
      advance(i);
      break;
    case "pick": {
      const [k, x] = v.split(":");
      if (k === "Diet") draft[k] = x;
      else toggle(draft[k], k === "days" ? Number(x) : x);
      for (const b of dialog.querySelectorAll('button[data-act="pick"]')) {
        if (!b.dataset.v.startsWith(k + ":")) continue;
        const y = b.dataset.v.split(":")[1],
          on =
            k === "Diet"
              ? draft[k] === y
              : draft[k].includes(k === "days" ? Number(y) : y);
        if (b.getAttribute("aria-pressed") === String(on)) continue;
        b.setAttribute("aria-pressed", String(on));
        b.classList.toggle("active", on);
        if (on) b.insertAdjacentHTML("beforeend", icon("check"));
        else b.lastElementChild?.remove();
      }
      break;
    }
    case "price":
      $("#budget").value = v;
      break;
    case "slot":
      details(byId(slot.id), null, slot);
      break;
    case "day":
      activeDay = i;
      render();
      break;
    case "swap": {
      const alts = choices(
        recipes,
        db.profile,
        slot.meal,
        db.slots,
        slot.day,
      ).filter((r) => r.id !== slot.id);
      modal(
        "Đổi món · " + mealNames()[slot.meal],
        alts
          .map((f) =>
            item(
              f,
              "replace",
              v + ":" + f.id,
              money(shopping([f], db.profile).net) +
                " · " +
                (f.cookMinutes + f.prepMinutes) +
                " phút",
            ),
          )
          .join("") || empty("Không có món thay thế phù hợp với các bộ lọc."),
      );
      break;
    }
    case "replace": {
      const [index, id] = v.split(":");
      updateBasket(() => {
        db.slots[index].id = id;
      });
      done("Đã đổi món và cập nhật danh sách đi chợ.");
      break;
    }
    case "cost": {
      const { gross, saved, net, items } = basket();
      modal(
        "Hiệu quả tiết kiệm chi phí",
        metric("Giá trị nguyên liệu", money(gross)) +
          metric("Đã có trong bếp", money(saved)) +
          metric("Cần mua thêm", money(net)) +
          bar(saved, gross) +
          `<small>Ước tính khi có đủ ${new Set(items.filter((x) => x.owned).map((x) => x.tag)).size} loại nguyên liệu. Giá thay đổi theo nơi mua.</small>`,
        link("shop", "Danh sách đi chợ", "shopping-basket", "solid"),
      );
      break;
    }
    case "uncheck":
      db.checked = [];
      done();
      break;
    case "share":
      await share();
      break;
    case "print":
      window.print();
      break;
    case "csv":
      download("HealthFlow-di-cho", [
        [
          "Nguyên liệu",
          "Số lượng",
          "Đơn vị",
          "Giá ước tính (VND)",
          "Trạng thái",
        ],
        ...basket().items.map((x) => [
          x.name,
          Number(x.amount.toFixed(2)),
          x.unit,
          x.cost,
          x.owned
            ? "Có sẵn"
            : db.checked.includes(x.key)
              ? "Đã mua"
              : "Cần mua",
        ]),
        ["Tổng cần mua", "", "", basket().net, ""],
        ["Tiết kiệm", "", "", basket().saved, ""],
      ]);
      break;
    case "exportLog":
      download("HealthFlow-nhat-ky", [
        [
          "Ngày",
          "Giờ",
          "Bữa",
          "Tên",
          "Phần",
          "Kcal",
          "Đạm (g)",
          "Tinh bột (g)",
          "Béo (g)",
          "Nước (ml)",
          "Ghi chú",
        ],
        ...db.log.map((e) => [
          e.date,
          e.time,
          mealNames()[e.meal],
          e.food.name,
          e.portion,
          ...["calories", "protein", "carbs", "fat"].map(
            (k) => +totals([e])[k].toFixed(1),
          ),
          "",
          e.note,
        ]),
        ...Object.keys(db.water).map((d) => [
          d,
          "",
          "",
          "Nước",
          "",
          "",
          "",
          "",
          "",
          water(d),
          "",
        ]),
      ]);
      break;
    case "showDay":
      date = v;
      navigate("today");
      break;
    case "period":
      period = i;
      render();
      break;
    case "photo":
    case "barcode":
      photo = "";
      scanPanel(a);
      break;
    case "capture":
    case "upload": {
      const input = $("#file");
      if (a === "capture") input.setAttribute("capture", "environment");
      else input.removeAttribute("capture");
      input.value = "";
      input.click();
      break;
    }
    case "guess":
      $("#photoQuery").value = v === "Cá kho tộ" ? "kho tộ" : v;
      photoSearch();
      break;
    case "photoSelect":
      details(byId(v), null, null, photo);
      break;
    case "repeatPhoto": {
      const e = db.log.find((x) => x.id === v);
      details(e.food, null, null, e.photo);
      break;
    }
    case "lookup":
      await lookup();
      break;
    case "usda":
      await usda();
      break;
  }
}
document.addEventListener("click", (e) => {
  const b = e.target.closest("[data-act]");
  if (b)
    act(b.dataset.act, b.dataset.v, b).catch((err) => {
      console.error(err);
      notify("Không hoàn thành thao tác. Hãy thử lại.");
    });
  if (e.target.closest("dialog a")) dialog.close();
});
document.addEventListener("input", ({ target: t }) => {
  if (t.id === "query") {
    query = t.value;
    limit = 24;
    if (filter === "usda") filter = "all";
    $("#results").innerHTML = results();
  }
  if (t.id === "photoQuery") photoSearch();
  if (t.id === "tagSearch")
    for (const b of $("#tagList").querySelectorAll("button"))
      b.hidden = !fold(b.textContent).includes(fold(t.value));
  if (t.id === "portion" && t.validity.valid) {
    $("#macros").innerHTML = macros(focused, portionValue());
    $("#energy").innerHTML = metric(
      "Năng lượng",
      num(focused.calories * portionValue()) + " kcal",
    );
  }
});
document.addEventListener("change", ({ target: t }) => {
  if (t.id === "file") scan(t.files[0], t.dataset.kind);
  if (t.id === "date" && t.value) {
    date = t.value;
    render();
  }
  if (t.id === "group") {
    group = t.value;
    limit = 24;
    $("#results").innerHTML = results();
  }
  if (t.dataset.check) {
    toggle(db.checked, t.dataset.check);
    persist();
    render();
  }
});
async function start() {
  [icons, foods, recipes, ingredients, options, config] = await Promise.all(
    [
      "icons",
      "vn_foods",
      "smart_recipes",
      "ingredients",
      "options",
      "config",
    ].map((k) => get(k + ".json")),
  );
  ingredients.forEach((f) =>
    Object.assign(f, { byWeight: true, servingGrams: 100 }),
  );
  recipes.forEach((r) => (r.calories = r.caloriesPerServing));
  let cached = {};
  try {
    cached = JSON.parse(localStorage.getItem(key) || "{}");
    document.documentElement.dataset.bsTheme =
      localStorage.getItem("healthflow_portal_theme") || "light";
  } catch {
    notify("Không đọc được dữ liệu đã lưu.");
  }
  db = {
    log: [],
    custom: [],
    fav: [],
    groups: [],
    water: {},
    times: {},
    slots: [],
    checked: [],
    saved: [],
    profile: structuredClone(initialProfile),
    goals: { calories: 0, water: 0, protein: 0, carbs: 0, fat: 0, cup: 250 },
    ...cached,
  };
  date = today();
  render();
  let last = "";
  setInterval(() => {
    const now = mealTime();
    if (last === now) return;
    last = now;
    const names = Object.keys(db.times)
      .filter((k) => db.times[k] === now)
      .map((k) => mealNames()[k]);
    if (names.length) notify("Đến giờ " + names.join(", "));
  }, 15000);
  if ("serviceWorker" in navigator)
    navigator.serviceWorker
      .register("./worker.js")
      .catch(() => notify("Chưa thể lưu tài nguyên ngoại tuyến."));
}
start().catch((err) => {
  console.error(err);
  main.innerHTML = empty(
    "Chưa tải được dữ liệu dinh dưỡng. Vui lòng kiểm tra kết nối và tải lại trang.",
  );
});

// Keep horizontal filters and charts independently scrollable.
let swipe;
main.addEventListener(
  "touchstart",
  (e) => {
    swipe = null;
    if (
      e.touches.length !== 1 ||
      !primaryTabs.includes(tab) ||
      e.target.closest("input,select,.strip,.chart,textarea")
    )
      return;
    const { clientX: x, clientY: y } = e.touches[0];
    if (x > 24 && x < innerWidth - 24) swipe = { x, y, tab };
  },
  { passive: true },
);
main.addEventListener("touchcancel", () => (swipe = null));
main.addEventListener(
  "touchend",
  (e) => {
    const start = swipe;
    swipe = null;
    if (!start || start.tab !== tab || e.touches.length || dialog.open) return;
    const dx = e.changedTouches[0].clientX - start.x,
      dy = e.changedTouches[0].clientY - start.y;
    if (Math.abs(dx) < Math.max(65, Math.abs(dy) * 2)) return;
    const next = primaryTabs[primaryTabs.indexOf(tab) - Math.sign(dx)];
    if (next) navigate(next);
  },
  { passive: true },
);

// The sheet's handle is separate from the scrolling form and its buttons.
let drag;
dialog.addEventListener("pointerdown", (e) => {
  if (
    !e.isPrimary ||
    e.button !== 0 ||
    innerWidth > 740 ||
    !e.target.closest(".dhead") ||
    e.target.closest("button")
  )
    return;
  drag = { id: e.pointerId, top: e.clientY };
  dialog.setPointerCapture(e.pointerId);
});
dialog.addEventListener("pointermove", (e) => {
  if (drag?.id !== e.pointerId || motion.matches) return;
  dialog.style.translate = "0 " + Math.max(0, e.clientY - drag.top) + "px";
});
function releaseSheet(e) {
  if (drag?.id !== e.pointerId) return;
  const distance = Math.max(0, e.clientY - drag.top);
  drag = null;
  dialog.style.removeProperty("translate");
  if (e.type === "pointerup" && distance > 80) dialog.close();
  else if (dialog.open)
    animate(
      dialog,
      [{ translate: "0 " + distance + "px" }, { translate: "0 0" }],
      { duration: 180 },
    );
}
dialog.addEventListener("pointerup", releaseSheet);
dialog.addEventListener("pointercancel", releaseSheet);
dialog.addEventListener("close", () => {
  drag = null;
  dialog.style.removeProperty("translate");
});
