import { fold } from "./planner.js";
const names = {
  protein: /\b(protein|chat dam|dam)\b/,
  carbs: /\b(carbohydrates?|carbs?|chat bot duong|tinh bot|glucid)\b/,
  fat: /\b(fat|chat beo|lipid)\b/,
  fiber: /\b(fib[re]+|chat xo)\b/,
  sugar: /\b(sugars?|duong)\b/,
  sodium: /\b(sodium|natri)\b/,
  calcium: /\b(calcium|canxi)\b/,
  iron: /\b(iron|sat)\b/,
};
export function parseLabel(text) {
  const lines = text.split("\n").map(fold).filter(Boolean);
  const values = {};
  for (const [i, line] of lines.entries()) {
    const next = /^\d/.test(lines[i + 1]) ? lines[i + 1] : "";
    const row = line + " " + next;
    const energy = row.match(/(\d+(?:[.,]\d+)?)\s*(kcal|kj)\b/);
    if (energy)
      values.kcal ??= Math.round(
        parseFloat(energy[1].replace(",", ".")) /
          (energy[2] === "kj" ? 4.184 : 1),
      );
    else if (/^calories\s*:?\s*\d/.test(line))
      values.kcal ??= Number(line.match(/\d+/)[0]);
    for (const [name, pattern] of Object.entries(names)) {
      if (
        (name === "fat" && /saturat|trans|bao hoa/.test(line)) ||
        (name === "sugar" && /bot duong|added/.test(line))
      )
        continue;
      const hit = line.match(pattern);
      if (!hit) continue;
      const amount = row
        .slice(hit.index + hit[0].length)
        .match(/(\d+(?:[.,]\d+)?)\s*(mg|g)\b/);
      if (!amount) continue;
      const mg = ["sodium", "iron", "calcium"].includes(name);
      const value =
        (Number(amount[1].replace(",", ".")) *
          (amount[2] === "mg" ? 1 : 1000)) /
        (mg ? 1 : 1000);
      values[name] ??= Number(value.toFixed(2));
    }
  }
  return values;
}
export async function readLabel(file) {
  if (file.size > 24 * 1024 * 1024) throw Error("large image");
  await import("./assets/ocr/tesseract.min.js");
  const path = new URL("./assets/ocr/", import.meta.url).href;
  const worker = await window.Tesseract.createWorker("vie+eng", 1, {
    workerPath: path + "worker.min.js",
    corePath: path + "core.js",
    langPath: path,
    cacheMethod: "none",
    errorHandler: (err) => console.warn(err),
  });
  try {
    const { data } = await worker.recognize(file);
    return parseLabel(data.text);
  } finally {
    await worker.terminate();
  }
}
