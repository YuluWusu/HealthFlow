// Build the static portal from the same recipes, images and model as Flutter.
import {
  readFileSync as read,
  writeFileSync as write,
  cpSync,
  mkdirSync,
  readdirSync,
} from "node:fs";
import { createHash } from "node:crypto";
import { fileURLToPath } from "node:url";
process.chdir(fileURLToPath(new URL("../", import.meta.url)));
const root = "public/nutrition/",
  out = root + "assets/",
  app = "../../assets/";
mkdirSync(out, { recursive: true });
for (const file of ["bg_today", "bg_menu", "bg_stats", "calorie_bg"])
  copy(app + "images/home/" + file + ".jpg", file + ".jpg");
function copy(src, name) {
  cpSync(src, out + name, { recursive: true });
}
for (const file of ["ingredients", "vn_foods", "smart_recipes"])
  copy(app + "data/" + file + ".json", file + ".json");
for (const file of readdirSync(app + "images/food").filter((f) =>
  f.endsWith(".jpg"),
))
  copy(app + "images/food/" + file, file);
for (const file of readdirSync(app + "fonts").filter((f) =>
  /BeVietnamPro_(400|600|700)|OFL/.test(f),
))
  copy(app + "fonts/" + file, file);
for (const file of ["vn_food_lite0_v1.tflite", "vn_dishes.txt"])
  copy(app + "models/" + file, file);
for (const name of ["LICENSE-base.txt", "LICENSE-dataset.txt"])
  copy("../../tools/food_model/" + name, name);
const constants = read(
  "../../lib/features/meal_planner/models/meal_planner_constants.dart",
  "utf8",
);
const options = {};
for (const [, key, list] of constants.matchAll(
  /const List<OptionMeta> k(\w+)Options = \[([\s\S]*?)\];/g,
)) {
  options[key] = Object.fromEntries(
    [...list.matchAll(/id:\s*'([^']+)',\s*label:\s*'([^']+)'/g)].map(
      ([, id, label]) => [id, label],
    ),
  );
}
const recipes = JSON.parse(read(out + "smart_recipes.json"));
options.PantryIngredient = {
  ...options.PantryIngredient,
  ...options.DislikeIngredient,
};
for (const r of recipes)
  for (const i of r.ingredients) options.PantryIngredient[i.tag] ??= i.name;
write(out + "options.json", JSON.stringify(options));
console.log(
  Object.entries(options).map(([k, v]) => [k, Object.keys(v).length]),
);
const mp = "node_modules/@mediapipe/tasks-vision/";
copy(mp + "vision_bundle.mjs", "vision_bundle.js");
copy(mp + "wasm", "wasm");
copy("node_modules/@zxing/library/umd/index.min.js", "barcode.js");
for (const name of ["tesseract.min.js", "worker.min.js"]) {
  copy("node_modules/tesseract.js/dist/" + name, "ocr/" + name);
  copy(
    "node_modules/tesseract.js/dist/" + name + ".LICENSE.txt",
    "ocr/" + name + ".LICENSE.txt",
  );
}
copy(
  "node_modules/tesseract.js-core/tesseract-core-lstm.wasm.js",
  "ocr/core.js",
);
for (const lang of ["vie", "eng"])
  copy(
    "node_modules/@tesseract.js-data/" +
      lang +
      "/4.0.0_best_int/" +
      lang +
      ".traineddata.gz",
    "ocr/" + lang + ".traineddata.gz",
  );
for (const dir of [
  "lucide-static",
  "@zxing/library",
  "@zxing/text-encoding",
  "ts-custom-error",
  "tesseract.js",
  "tesseract.js-core",
]) {
  const license = readdirSync("node_modules/" + dir).find((f) =>
    /^LICENSE/i.test(f),
  );
  if (license)
    copy(
      "node_modules/" + dir + "/" + license,
      dir.split("/").at(-1) + "-license.txt",
    );
}
const icons = {};
for (const key of "utensils heart plus minus x camera search book-open chart-column calendar-days shopping-basket droplet glass-water settings-2 sun moon chevron-right chevron-left arrow-right arrow-left check chef-hat clock flame refrigerator cooking-pot wallet leaf users wheat-off salad soup coffee sandwich fish milk apple carrot beef egg vegan store microwave cup-soda wind pizza cookie trash-2 pencil share-2 download refresh-cw scan-barcode image shopping-cart list-checks copy alarm-clock folder-plus circle-check circle-help printer star sparkles rotate-ccw notebook-pen scale badge-check triangle-alert bookmark history sliders-horizontal".split(
  " ",
)) {
  icons[key] = read("node_modules/lucide-static/icons/" + key + ".svg", "utf8")
    .replace(/<!--[\s\S]*?-->/g, "")
    .trim();
}
write(out + "icons.json", JSON.stringify(icons));
const proxy = process.env.HEALTHFLOW_API_BASE_URL || "";
if (proxy && !/^https:\/\/[a-z0-9.-]+(:\d+)?\/?$/i.test(proxy))
  throw Error("Expected HTTPS origin");
write(out + "config.json", JSON.stringify({ proxy: proxy.replace(/\/$/, "") }));
const files = readdirSync(root, { recursive: true, withFileTypes: true })
  .filter(
    (e) =>
      e.isFile() && !["cache-list.json", "sw.js", "worker.js"].includes(e.name),
  )
  .map((e) =>
    (
      e.parentPath.replaceAll("\\", "/").replace(/\/$/, "") +
      "/" +
      e.name
    ).slice(root.length),
  )
  .sort();
const hash = createHash("sha256");
for (const file of files) hash.update(file).update(read(root + file));
const version = hash
  .update(read(root + "sw.js"))
  .update(read("public/styles.css"))
  .digest("hex")
  .slice(0, 14);
write(root + "cache-list.json", JSON.stringify({ version, files }));
write(
  root + "worker.js",
  read(root + "sw.js", "utf8").replace("__VERSION__", version),
);
