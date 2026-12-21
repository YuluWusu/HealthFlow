import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import {
  initialProfile as p,
  plan,
  shopping,
  choices,
  allowed,
  totals,
  fold,
  csv,
} from "../public/nutrition/planner.js";
const load = (path) =>
  readFileSync(new URL("../public/nutrition/" + path, import.meta.url), "utf8");
const data = (name) => JSON.parse(load("assets/" + name + ".json"));
const recipes = data("smart_recipes");
test("portal ships the Flutter catalog, labels and offline dependencies", () => {
  assert.equal(data("vn_foods").length, 1000);
  assert.equal(data("ingredients").length, 57);
  assert.equal(recipes.length, 63);
  assert.equal(load("assets/vn_dishes.txt").trim().split(/\r?\n/).length, 30);
  const { files } = JSON.parse(load("cache-list.json"));
  for (const file of [
    "vision_bundle.js",
    "vn_food_lite0_v1.tflite",
    "wasm/vision_wasm_internal.wasm",
    "barcode.js",
    "recipes_4.jpg",
  ])
    assert.ok(files.includes("assets/" + file), file);
});
test("week slots are valid, deterministic and swappable", () => {
  const slots = plan(recipes, p);
  assert.equal(slots.length, 21);
  assert.deepEqual(slots, plan(recipes, p));
  for (const s of slots) {
    const r = recipes.find((r) => r.id === s.id);
    assert.ok(allowed(r, p) && r.meals.includes(s.meal));
    assert.notEqual(choices(recipes, p, s.meal, slots, s.day)[0].id, s.id);
  }
});
test("never relax exclusions when no match exists", () => {
  for (const restrictions of [
    { Diet: "vegan" },
    { Appliance: [] },
    { DislikeIngredient: ["chicken"] },
    { Allergen: ["egg"] },
  ]) {
    const r = { ...recipes[0], allergens: ["egg"] };
    assert.ok(plan([r], { ...p, ...restrictions }).every((s) => s.id === null));
  }
  for (const key of Object.keys(data("options").Allergen))
    for (const r of recipes)
      if (allowed(r, { ...p, Allergen: [key] }))
        assert.ok(!r.allergens.includes(key));
});
test("pantry savings scale with portions and repeated ingredients", () => {
  const { items, gross, net, saved } = shopping([recipes[0], recipes[0]], {
    ...p,
    children: 1,
    PantryIngredient: ["chicken"],
  });
  assert.equal(items.length, 6);
  assert.equal(items.find((i) => i.tag === "chicken").amount, 448);
  assert.equal(saved, 57600);
  assert.equal(net + saved, gross);
  assert.equal(shopping(recipes, p).saved, 0);
});
test("Vietnamese search and partial servings", () => {
  assert.equal(fold(" Đậu Hũ "), "dau hu");
  const day = totals([{ food: { calories: 300, protein: 12 }, portion: 0.5 }]);
  assert.equal(day.calories, 150);
  assert.equal(day.protein, 6);
  assert.equal(day.fiber, 0);
});
test("CSV preserves accents, quotes and escapes spreadsheet formulas", () => {
  assert.equal(csv([['Rau, "củ"', "=1"]]), '\uFEFF"Rau, ""củ""","\'=1"');
});
import { parseLabel } from "../public/nutrition/label.js";
test("OCR accepts decimal commas, kJ and mg, skips fat and sugar subcategories", () => {
  assert.deepEqual(
    parseLabel(
      "Năng lượng 418,4 kJ\nChất đạm 5,2 g\nNatri 0.45g\nChất bột đường 20g\nSaturated Fat 1g\nTotal Fat 8g\nFiber\n500 mg",
    ),
    { kcal: 100, protein: 5.2, sodium: 450, carbs: 20, fat: 8, fiber: 0.5 },
  );
});
