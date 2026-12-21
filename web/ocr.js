// OCR en el navegador (solo para la versión web de pruebas). La app usa ML Kit.
window.reparteOcr = async function (dataUrl) {
  const worker = await Tesseract.createWorker('spa');
  try {
    await worker.setParameters({ tessedit_pageseg_mode: '6', preserve_interword_spaces: '1' });
    const { data } = await worker.recognize(dataUrl, {}, { blocks: true, text: false });
    const lines = [];
    for (const b of data.blocks || []) {
      for (const p of b.paragraphs || []) {
        for (const l of p.lines || []) {
          lines.push({
            bbox: l.bbox,
            baseline: l.baseline,
            words: (l.words || []).map(w => ({ text: w.text, bbox: w.bbox })),
          });
        }
      }
    }
    return JSON.stringify(lines);
  } finally {
    await worker.terminate();
  }
};
