let engine;
async function load() {
  const { FilesetResolver, ImageClassifier } = await import(
    "./assets/vision_bundle.js"
  );
  const wasm = await FilesetResolver.forVisionTasks(
    new URL("./assets/wasm", import.meta.url).href,
  );
  const labels = (await (await fetch("./assets/vn_dishes.txt")).text())
    .trim()
    .split(/\r?\n/);
  const model = await ImageClassifier.createFromOptions(wasm, {
    baseOptions: {
      modelAssetPath: new URL(
        "./assets/vn_food_lite0_v1.tflite",
        import.meta.url,
      ).href,
    },
    maxResults: 3,
    runningMode: "IMAGE",
  });
  return { model, labels };
}
export async function readPhoto(file, kind) {
  if (file.size > 24 * 1024 * 1024) throw Error("large image");
  const img = new Image();
  img.src = URL.createObjectURL(file);
  try {
    await img.decode();
    if (kind === "barcode") {
      if ("BarcodeDetector" in window) {
        try {
          const [code] = await new BarcodeDetector().detect(img);
          if (code) return code.rawValue;
        } catch {}
      }
      if (!window.ZXing) await import("./assets/barcode.js");
      return (
        await new window.ZXing.BrowserMultiFormatReader().decodeFromImageElement(
          img,
        )
      ).getText();
    }
    engine ??= load().catch((e) => {
      engine = null;
      throw e;
    });
    const { model, labels } = await engine;
    const canvas = document.createElement("canvas");
    const ctx = canvas.getContext("2d");
    canvas.width = canvas.height = 224;
    ctx.drawImage(img, 0, 0, 224, 224);
    const predictions = model
      .classify(canvas)
      .classifications[0].categories.map((c) => ({
        name: labels[c.index],
        score: c.score,
      }))
      .filter((c) => c.name);
    const scale = Math.min(1, 280 / Math.max(img.width, img.height));
    canvas.width = Math.max(1, img.width * scale);
    canvas.height = Math.max(1, img.height * scale);
    ctx.drawImage(img, 0, 0, canvas.width, canvas.height);
    return { preview: canvas.toDataURL("image/jpeg", 0.72), predictions };
  } finally {
    URL.revokeObjectURL(img.src);
  }
}
