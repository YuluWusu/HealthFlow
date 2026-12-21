export const initialProfile = {
  adults: 1,
  children: 0,
  ShoppingChannel: ["traditional_market"],
  MealType: ["breakfast", "lunch", "dinner"],
  days: [1, 2, 3, 4, 5, 6, 7],
  Vibe: ["family", "quick_easy"],
  Diet: "none",
  Appliance: ["stove", "rice_cooker"],
  Allergen: [],
  DislikeIngredient: [],
  PantryIngredient: [],
  budget: 350000,
  target: 0,
};
const allergens = {
  seafood: ["fish", "shrimp", "shrimp_paste"],
  shellfish: ["shrimp", "shrimp_paste"],
  peanut: ["peanut"],
  dairy: ["milk", "yogurt", "cheese"],
  egg: ["egg"],
  soy: ["tofu", "edamame"],
  sesame: ["sesame"],
  gluten: ["bread"],
};
const meat = [
  "chicken",
  "pork",
  "beef",
  "fish",
  "shrimp",
  "offal",
  "shrimp_paste",
  "seafood",
  "shellfish",
];
export const servings = (p) => p.adults + p.children * 0.6;
export const sum = (items, fn) => items.reduce((a, x) => a + fn(x), 0);
export const fold = (s) =>
  s
    .toLowerCase()
    .normalize("NFD")
    .replace(/\p{M}/gu, "")
    .replaceAll("đ", "d")
    .trim();
export function allowed(r, p) {
  const tags = new Set([
    ...r.ingredientTags,
    ...r.ingredients.map((i) => i.tag),
  ]);
  if (
    p.Allergen.some(
      (a) =>
        r.allergens.includes(a) ||
        (a === "seafood" && r.allergens.includes("shellfish")) ||
        allergens[a].some((t) => tags.has(t)),
    )
  )
    return false;
  if (p.DislikeIngredient.some((t) => tags.has(t))) return false;
  if (p.Diet !== "none" && !r.diets.includes(p.Diet)) return false;
  const forbidden =
    p.Diet === "vegan"
      ? [...meat, "egg", "milk", "yogurt", "cheese", "honey", "dairy"]
      : p.Diet === "vegetarian"
        ? meat
        : [];
  return (
    !forbidden.some((t) => tags.has(t) || r.allergens.includes(t)) &&
    r.requiredAppliances.every(
      (a) => a === "no_cook" || p.Appliance.includes(a),
    )
  );
}
const factors = {
  traditional_market: 1,
  supermarket: 1.15,
  convenience_store: 1.28,
  organic_market: 1.35,
};
export function shopping(recipes, p) {
  const multiplier =
    servings(p) *
    (p.ShoppingChannel.length
      ? sum(p.ShoppingChannel, (k) => factors[k]) / p.ShoppingChannel.length
      : 1);
  const groups = new Map();
  for (const r of recipes)
    for (const i of r.ingredients) {
      const key = [i.tag, i.name, i.unit].join("|");
      const line = groups.get(key) ?? {
        key,
        name: i.name,
        tag: i.tag,
        unit: i.unit,
        amount: 0,
        cost: 0,
        owned: p.PantryIngredient.includes(i.tag),
      };
      line.cost += Math.round(i.estimatedVnd * multiplier);
      line.amount += i.amountPerAdult * servings(p);
      groups.set(key, line);
    }
  const items = [...groups.values()].sort((a, b) => b.cost - a.cost);
  const gross = sum(items, (x) => x.cost),
    net = sum(items, (x) => (x.owned ? 0 : x.cost));
  return { items, gross, net, saved: gross - net };
}
export function choices(catalog, p, meal, prior = [], day = 1) {
  const target = p.budget / (p.MealType.length * p.days.length);
  const candidates = catalog.filter(
    (r) => allowed(r, p) && r.meals.includes(meal),
  );
  return candidates
    .map((r) => {
      const { net, saved } = shopping([r], p);
      const matches = r.ingredientTags.filter((t) =>
        p.PantryIngredient.includes(t),
      ).length;
      let score =
        matches * 38 +
        (24 * matches) / Math.max(1, r.ingredientTags.length) +
        Math.min(20, saved / 1000);
      score += 22 * r.vibes.filter((v) => p.Vibe.includes(v)).length;
      if (p.Vibe.includes("quick_easy") && r.prepMinutes + r.cookMinutes <= 20)
        score += 15;
      if (target)
        score +=
          net <= target
            ? 18 + 12 * (1 - net / target) + (p.Vibe.includes("budget") ? 8 : 0)
            : -28 * Math.min(3, net / target - 1);
      if (p.target) {
        const aim =
          p.target *
          { breakfast: 0.25, lunch: 0.35, dinner: 0.3, snack: 0.1 }[meal];
        const gap = Math.abs(r.caloriesPerServing - aim) / Math.max(100, aim);
        score += gap <= 0.25 ? 35 * (1 - gap) : Math.max(-45, 15 - 40 * gap);
      }
      for (const s of prior)
        if (s.id === r.id)
          score -= s.day === day ? 800 : s.day === day - 1 ? 500 : 40;
      return { r, score };
    })
    .sort((a, b) => b.score - a.score)
    .map((x) => x.r);
}
export function plan(catalog, p) {
  const slots = [];
  for (const day of [...p.days].sort((a, b) => a - b))
    for (const meal of ["breakfast", "lunch", "dinner", "snack"]) {
      if (p.MealType.includes(meal))
        slots.push({
          day,
          meal,
          id: choices(catalog, p, meal, slots, day)[0]?.id ?? null,
        });
    }
  return slots;
}
export const csv = (rows) =>
  "\uFEFF" +
  rows
    .map((row) =>
      row
        .map(
          (x) =>
            '"' +
            String(x)
              .replace(/^[=+\-@]/, "'$&")
              .replaceAll('"', '""') +
            '"',
        )
        .join(","),
    )
    .join("\r\n");
export function totals(log) {
  return Object.fromEntries(
    [
      "calories",
      "protein",
      "carbs",
      "fat",
      "fiber",
      "sugar",
      "sodium",
      "iron",
      "calcium",
    ].map((k) => [k, sum(log, (e) => (e.food[k] || 0) * e.portion)]),
  );
}
