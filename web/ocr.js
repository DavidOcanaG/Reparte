// OCR en el navegador (solo para la versión web de pruebas; la app usa ML Kit).
// 1) recorta el papel del ticket, 2) lo endereza, 3) lo binariza y limpia el ruido,
// 4) Tesseract. Devuelve la foto recortada y enderezada (para mostrarla) y las palabras.
(function () {
  function loadImage(src) {
    return new Promise((res, rej) => {
      const im = new Image();
      im.onload = () => res(im);
      im.onerror = rej;
      im.src = src;
    });
  }

  function canvas(w, h) {
    const c = document.createElement('canvas');
    c.width = w; c.height = h;
    return c;
  }

  function integral(src, w, h) {
    const I = new Float64Array((w + 1) * (h + 1));
    for (let y = 0; y < h; y++) {
      let row = 0;
      for (let x = 0; x < w; x++) {
        row += src[y * w + x];
        I[(y + 1) * (w + 1) + x + 1] = I[y * (w + 1) + x + 1] + row;
      }
    }
    return I;
  }

  function boxSum(I, w, h, x, y, r) {
    const x0 = Math.max(0, x - r), y0 = Math.max(0, y - r);
    const x1 = Math.min(w, x + r + 1), y1 = Math.min(h, y + r + 1);
    const W = w + 1;
    return [I[y1 * W + x1] - I[y0 * W + x1] - I[y1 * W + x0] + I[y0 * W + x0], (x1 - x0) * (y1 - y0)];
  }

  // Dilatación / erosión rectangular (radios rx, ry) sobre máscara 0/1.
  function morphRect(mask, w, h, rx, ry, dilate) {
    const I = integral(mask, w, h), W1 = w + 1, out = new Uint8Array(w * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const x0 = Math.max(0, x - rx), y0 = Math.max(0, y - ry);
      const x1 = Math.min(w, x + rx + 1), y1 = Math.min(h, y + ry + 1);
      const s = I[y1 * W1 + x1] - I[y0 * W1 + x1] - I[y1 * W1 + x0] + I[y0 * W1 + x0];
      out[y * w + x] = dilate ? (s > 0 ? 1 : 0) : (s === (x1 - x0) * (y1 - y0) ? 1 : 0);
    }
    return out;
  }

  // Componentes conexas (8-vecinos): etiquetas y cajas.
  function components(mask, w, h) {
    const lab = new Int32Array(w * h).fill(-1), comps = [], stack = [];
    for (let i = 0; i < w * h; i++) {
      if (!mask[i] || lab[i] >= 0) continue;
      const id = comps.length;
      let x0 = w, y0 = h, x1 = 0, y1 = 0, area = 0;
      lab[i] = id; stack.push(i);
      while (stack.length) {
        const p = stack.pop(), px = p % w, py = (p - px) / w;
        area++;
        if (px < x0) x0 = px; if (px > x1) x1 = px; if (py < y0) y0 = py; if (py > y1) y1 = py;
        for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
          const nx = px + dx, ny = py + dy;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          const q = ny * w + nx;
          if (mask[q] && lab[q] < 0) { lab[q] = id; stack.push(q); }
        }
      }
      comps.push({ x0, y0, x1, y1, w: x1 - x0 + 1, h: y1 - y0 + 1, area });
    }
    return { lab, comps };
  }

  // Zona del ticket: se buscan líneas de texto (caracteres alineados) y se toma el
  // bloque principal, ampliándolo con las líneas que caen encima o debajo.
  // No depende del color del fondo (mesa, bandeja metálica, mantel...).
  // Reduce por mitades (equivale a promediar píxeles): evita el ruido del
  // redimensionado rápido de algunos navegadores.
  function downscale(img, w, h) {
    let src = img, sw = img.width, sh = img.height;
    while (sw / 2 >= w && sh / 2 >= h) {
      const nw = Math.round(sw / 2), nh = Math.round(sh / 2);
      const c = canvas(nw, nh), x = c.getContext('2d');
      x.imageSmoothingEnabled = true; x.imageSmoothingQuality = 'high';
      x.drawImage(src, 0, 0, sw, sh, 0, 0, nw, nh);
      src = c; sw = nw; sh = nh;
    }
    const c = canvas(w, h), x = c.getContext('2d');
    x.imageSmoothingEnabled = true; x.imageSmoothingQuality = 'high';
    x.drawImage(src, 0, 0, sw, sh, 0, 0, w, h);
    return c;
  }

  function textBox(img) {
    const s = 1000 / Math.max(img.width, img.height);
    const w = Math.round(img.width * s), h = Math.round(img.height * s);
    const c = downscale(img, w, h);
    const g = grayOf(c), I = integral(g, w, h);
    const ink = new Uint8Array(w * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const [sum, n] = boxSum(I, w, h, x, y, 12);
      ink[y * w + x] = g[y * w + x] <= sum / n - 12 ? 1 : 0;
    }
    const cc = components(ink, w, h);
    const okChar = cc.comps.map(b => b.h >= 5 && b.h <= 50 && b.w <= b.h * 3 && b.area >= 8 && b.area >= 0.15 * b.w * b.h);
    const chars = new Uint8Array(w * h);
    for (let i = 0; i < w * h; i++) if (cc.lab[i] >= 0 && okChar[cc.lab[i]]) chars[i] = 1;

    const linesMask = morphRect(chars, w, h, 6, 1, true);
    const lc = components(linesMask, w, h);
    const okLine = lc.comps.map(b => b.w >= 35 && b.h <= 60 && b.w >= 2.5 * b.h);
    const L = new Uint8Array(w * h);
    for (let i = 0; i < w * h; i++) if (lc.lab[i] >= 0 && okLine[lc.lab[i]]) L[i] = 1;
    const blobs = lc.comps.filter((_, i) => okLine[i]);
    if (!blobs.length) return { x: 0, y: 0, w: img.width, h: img.height };

    const stack = morphRect(morphRect(L, w, h, 15, 15, true), w, h, 15, 15, false);
    const sc = components(stack, w, h);
    const score = new Float64Array(sc.comps.length);
    for (let i = 0; i < w * h; i++) if (L[i] && sc.lab[i] >= 0) score[sc.lab[i]]++;
    if (!sc.comps.length) return { x: 0, y: 0, w: img.width, h: img.height };
    let best = 0;
    for (let i = 1; i < score.length; i++) if (score[i] > score[best]) best = i;
    let { x0, y0, x1, y1 } = sc.comps[best];

    for (let changed = true; changed;) {
      changed = false;
      for (const b of blobs) {
        if (b.x0 >= x0 && b.y0 >= y0 && b.x1 <= x1 && b.y1 <= y1) continue;
        const ov = Math.min(x1, b.x1) - Math.max(x0, b.x0);
        const gap = Math.max(0, b.y0 - y1, y0 - b.y1);
        if (ov >= 0.4 * b.w && gap <= 0.08 * h) {
          x0 = Math.min(x0, b.x0); y0 = Math.min(y0, b.y0);
          x1 = Math.max(x1, b.x1); y1 = Math.max(y1, b.y1);
          changed = true;
        }
      }
    }
    const m = Math.round(0.025 * Math.max(w, h));
    x0 = Math.max(0, x0 - m); y0 = Math.max(0, y0 - m);
    x1 = Math.min(w - 1, x1 + m); y1 = Math.min(h - 1, y1 + m);
    return { x: x0 / s, y: y0 / s, w: (x1 - x0 + 1) / s, h: (y1 - y0 + 1) / s };
  }

  function grayOf(c) {
    const d = c.getContext('2d').getImageData(0, 0, c.width, c.height).data;
    const g = new Float64Array(c.width * c.height);
    for (let i = 0; i < g.length; i++) g[i] = 0.299 * d[i * 4] + 0.587 * d[i * 4 + 1] + 0.114 * d[i * 4 + 2];
    return g;
  }

  // Umbral adaptativo por media local (como OpenCV ADAPTIVE_THRESH_MEAN_C). 1 = tinta.
  function binarize(g, w, h) {
    const I = integral(g, w, h), ink = new Uint8Array(w * h);
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const [s, n] = boxSum(I, w, h, x, y, 20);
      ink[y * w + x] = g[y * w + x] <= s / n - 15 ? 1 : 0;
    }
    return ink;
  }

  // Ángulo (radianes) que deja las filas de texto horizontales.
  function skewAngle(ink, w, h) {
    const step = Math.max(1, Math.round(Math.max(w, h) / 800));
    const pts = [];
    for (let y = 0; y < h; y += step) for (let x = 0; x < w; x += step) {
      if (ink[y * w + x]) pts.push(x - w / 2, y - h / 2);
    }
    let best = 0, bestV = -1;
    const bins = Math.ceil((w + h) / step) + 2;
    for (let deg = -10; deg <= 10.001; deg += 0.5) {
      const a = deg * Math.PI / 180, sn = Math.sin(a), cs = Math.cos(a);
      const hist = new Float64Array(bins);
      for (let i = 0; i < pts.length; i += 2) {
        const yy = (pts[i] * sn + pts[i + 1] * cs) / step + bins / 2;
        hist[yy | 0]++;
      }
      let m = 0; for (const v of hist) m += v; m /= bins;
      let v = 0; for (const x of hist) v += (x - m) * (x - m);
      if (v > bestV) { bestV = v; best = a; }
    }
    return best;
  }

  // Quita motas y manchas grandes (texturas del fondo, cubiertos...).
  function despeckle(ink, w, h) {
    const seen = new Uint8Array(w * h), out = new Uint8Array(w * h);
    const stack = [], comp = [];
    for (let i = 0; i < w * h; i++) {
      if (!ink[i] || seen[i]) continue;
      comp.length = 0; stack.push(i); seen[i] = 1;
      let x0 = w, y0 = h, x1 = 0, y1 = 0;
      while (stack.length) {
        const p = stack.pop(); comp.push(p);
        const px = p % w, py = (p - px) / w;
        if (px < x0) x0 = px; if (px > x1) x1 = px; if (py < y0) y0 = py; if (py > y1) y1 = py;
        for (let dy = -1; dy <= 1; dy++) for (let dx = -1; dx <= 1; dx++) {
          const nx = px + dx, ny = py + dy;
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          const q = ny * w + nx;
          if (ink[q] && !seen[q]) { seen[q] = 1; stack.push(q); }
        }
      }
      const keep = comp.length >= 25 && (y1 - y0) <= h * 0.08 && (x1 - x0) <= w * 0.5;
      if (keep) for (const p of comp) out[p] = 1;
    }
    return out;
  }

  window.__reparteTextBox = textBox;

  window.reparteOcr = async function (dataUrl) {
    const img = await loadImage(dataUrl);
    const box = textBox(img);
    const scale = Math.min(2000, Math.max(1400, box.w)) / box.w;
    const W = Math.round(box.w * scale), H = Math.round(box.h * scale);

    const crop = canvas(W, H), kctx = crop.getContext('2d');
    kctx.imageSmoothingEnabled = true; kctx.imageSmoothingQuality = 'high';
    kctx.drawImage(img, box.x, box.y, box.w, box.h, 0, 0, W, H);
    const angle = skewAngle(binarize(grayOf(crop), W, H), W, H);

    // Foto recortada y enderezada: es la que verá el usuario.
    const color = canvas(W, H), cctx = color.getContext('2d');
    cctx.imageSmoothingEnabled = true; cctx.imageSmoothingQuality = 'high';
    cctx.fillStyle = '#fff'; cctx.fillRect(0, 0, W, H);
    cctx.translate(W / 2, H / 2); cctx.rotate(angle); cctx.drawImage(crop, -W / 2, -H / 2);

    const ink = despeckle(binarize(grayOf(color), W, H), W, H);
    const bin = canvas(W, H), bctx = bin.getContext('2d');
    const id = bctx.createImageData(W, H);
    for (let i = 0; i < W * H; i++) {
      const v = ink[i] ? 0 : 255;
      id.data[i * 4] = id.data[i * 4 + 1] = id.data[i * 4 + 2] = v; id.data[i * 4 + 3] = 255;
    }
    bctx.putImageData(id, 0, 0);

    const worker = await Tesseract.createWorker('spa');
    let data;
    try {
      await worker.setParameters({ tessedit_pageseg_mode: '6', preserve_interword_spaces: '1' });
      ({ data } = await worker.recognize(bin, {}, { blocks: true, text: true }));
    } finally {
      await worker.terminate();
    }
    const lines = [];
    for (const b of data.blocks || []) for (const p of b.paragraphs || []) for (const l of p.lines || []) {
      lines.push({
        bbox: l.bbox,
        baseline: l.baseline,
        words: (l.words || []).map(w => ({ text: w.text, bbox: w.bbox })),
      });
    }
    window.__reparteDebug = { color, bin, box, angle, text: data.text };
    return JSON.stringify({
      image: color.toDataURL('image/jpeg', 0.85),
      width: W, height: H, lines,
    });
  };
})();
