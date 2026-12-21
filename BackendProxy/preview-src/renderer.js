
(function(){
  var THEMES = __AWM_THEMES__;
  var REF_SIZES = {
    small:  { w: 170, h: 170, label: "Small · 170×170" },
    medium: { w: 360, h: 170, label: "Medium · 360×170" },
    large:  { w: 360, h: 360, label: "Large · 360×360" }
  };
  var COLORS = {
    ink:"var(--fg)", muted:"var(--muted)", accent:"var(--accent)",
    blue:"#60a5fa", indigo:"#818cf8", purple:"#c084fc", pink:"#f472b6",
    coral:"#fb7185", red:"#f87171", orange:"#fb923c", amber:"#fbbf24",
    yellow:"#fde047", lime:"#a3e635", green:"#4ade80", mint:"#6ee7b7",
    teal:"#5eead4", cyan:"#67e8f9"
  };
  var FONTS = {
    system:'-apple-system,BlinkMacSystemFont,"SF Pro Display","Segoe UI",Roboto,sans-serif',
    rounded:'ui-rounded,"SF Pro Rounded",-apple-system,BlinkMacSystemFont,sans-serif',
    serif:'ui-serif,"New York",Georgia,serif',
    monospaced:'ui-monospace,"SF Mono",Menlo,monospace',
    avenirNext:'"Avenir Next",-apple-system,sans-serif',
    futura:'Futura,-apple-system,sans-serif',
    georgia:'Georgia,serif',
    helveticaNeue:'"Helvetica Neue",Arial,sans-serif',
    americanTypewriter:'"American Typewriter",monospace',
    menlo:'Menlo,ui-monospace,monospace',
    copperplate:'Copperplate,serif',
    optima:'Optima,sans-serif'
  };
  var SYMS = {
    "drop.fill":"💧","drop":"💧","flame.fill":"🔥","flame":"🔥","bolt.fill":"⚡",
    "sun.max.fill":"☀️","moon.fill":"🌙","cloud.fill":"☁️","cloud.sun.fill":"⛅",
    "star.fill":"★","heart.fill":"♥","calendar":"📅","clock.fill":"🕐","clock":"🕐",
    "alarm.fill":"⏰","timer":"⏱","checkmark":"✓","checkmark.circle.fill":"✓",
    "circle":"○","plus":"＋","minus":"－","arrow.up.right":"↗","arrow.down.right":"↘",
    "arrow.clockwise":"↻","sparkles":"✦","figure.walk":"🚶","figure.run":"🏃",
    "cup.and.saucer.fill":"☕","leaf.fill":"🌿","cart.fill":"🛒","bag.fill":"🛍",
    "dollarsign.circle.fill":"$","chart.bar.fill":"▮","chart.line.uptrend.xyaxis":"↗",
    "tram.fill":"🚊","car.fill":"🚗","airplane":"✈","book.fill":"📖","bell.fill":"🔔",
    "location.fill":"📍","trophy.fill":"🏆","target":"◎","brain.head.profile":"◉",
    "bed.double.fill":"🛏","music.note":"♪","camera.fill":"📷","link":"🔗",
    "safari.fill":"🧭","video.fill":"📹","fork.knife":"🍴","dumbbell.fill":"🏋️"
  };
  var STANDALONE = !!window.__AWM_STANDALONE;
  var state = { payload: null, snap: null, undo: [], family: "medium" };

  function clr(c, fb){ return (c && COLORS[c]) ? COLORS[c] : (fb || "var(--fg)"); }
  function el(tag, cls, text){
    var n = document.createElement(tag);
    if (cls) n.className = cls;
    if (text !== undefined && text !== null) n.textContent = String(text);
    return n;
  }
  function svgEl(tag, attrs){
    var n = document.createElementNS("http://www.w3.org/2000/svg", tag);
    if (attrs) for (var k in attrs) n.setAttribute(k, String(attrs[k]));
    return n;
  }
  function cloneSnap(s){
    s = s || {};
    return {
      strings: Object.assign({}, s.strings || {}),
      numbers: Object.assign({}, s.numbers || {}),
      stringArrays: Object.assign({}, s.stringArrays || {}),
      numberArrays: Object.assign({}, s.numberArrays || {}),
      timestamps: Object.assign({}, s.timestamps || {}),
      checklists: JSON.parse(JSON.stringify(s.checklists || {}))
    };
  }
  function fmtNum(v){
    var n = Number(v);
    if (!isFinite(n)) return String(v);
    if (Math.abs(n) >= 1000 && Number.isInteger(n)) return n.toLocaleString("en-US");
    return Number.isInteger(n) ? String(n) : String(Math.round(n * 100) / 100);
  }
  function readText(node){
    var s = state.snap;
    if (node.bindKey && s) {
      if (s.strings && s.strings[node.bindKey] !== undefined) return String(s.strings[node.bindKey]);
      if (s.numbers && s.numbers[node.bindKey] !== undefined) return fmtNum(s.numbers[node.bindKey]);
    }
    return node.content !== undefined ? String(node.content) : (node.literal !== undefined ? String(node.literal) : (node.title || ""));
  }
  function readNum(key, fb){
    var s = state.snap;
    if (key && s && s.numbers && s.numbers[key] !== undefined) {
      var n = Number(s.numbers[key]);
      if (isFinite(n)) return n;
    }
    return fb;
  }
  function readNums(key, fb){
    var s = state.snap;
    if (key && s && s.numberArrays && Array.isArray(s.numberArrays[key]) && s.numberArrays[key].length) {
      return s.numberArrays[key].map(function(x){ return Number(x) || 0; });
    }
    return fb;
  }
  function readStrs(key, fb){
    var s = state.snap;
    if (key && s && s.stringArrays && Array.isArray(s.stringArrays[key]) && s.stringArrays[key].length) {
      return s.stringArrays[key].map(String);
    }
    return fb;
  }
  function symGlyph(name){
    if (!name) return "✦";
    if (SYMS[name]) return SYMS[name];
    var parts = String(name).split(".");
    if (SYMS[parts[0]]) return SYMS[parts[0]];
    return "●";
  }
  function pushUndo(){
    state.undo.push(cloneSnap(state.snap));
    if (state.undo.length > 20) state.undo.shift();
  }
  function applyAction(action){
    if (!action || !state.snap) return;
    var s = state.snap;
    if (action.type === "undoCounter") {
      if (state.undo.length > 0) { state.snap = state.undo.pop(); renderWidgetOnly(); }
      return;
    }
    if (action.type === "incrementCounter" && action.counterKey) {
      pushUndo();
      var step = Number(action.step !== undefined ? action.step : 1);
      var cur = Number(s.numbers[action.counterKey] || 0) + step;
      if (action.minValue !== undefined && action.minValue !== null && cur < Number(action.minValue)) cur = Number(action.minValue);
      if (action.maxValue !== undefined && action.maxValue !== null && cur > Number(action.maxValue)) {
        cur = action.wrapToZero ? Number(action.minValue || 0) : Number(action.maxValue);
      }
      s.numbers[action.counterKey] = Math.round(cur * 100) / 100;
      renderWidgetOnly();
    } else if (action.type === "toggleChecklistItem" && action.itemsKey && Array.isArray(s.checklists[action.itemsKey])) {
      var idx = action.itemIndex !== undefined ? action.itemIndex : (action.index || 0);
      var item = s.checklists[action.itemsKey][idx];
      if (item) { pushUndo(); item.done = !item.done; renderWidgetOnly(); }
    } else if (action.type === "toggleFlag" && action.flagKey) {
      pushUndo();
      var curF = s.strings[action.flagKey];
      s.strings[action.flagKey] = (curF === "true" || curF === "on" || curF === "1") ? "false" : "true";
      renderWidgetOnly();
    } else if ((action.type === "cycleState" || action.type === "setState") && action.stateKey) {
      pushUndo();
      if (action.type === "setState") {
        s.strings[action.stateKey] = String(action.value || "");
      } else if (Array.isArray(action.options) && action.options.length) {
        var si = action.options.indexOf(s.strings[action.stateKey]);
        s.strings[action.stateKey] = action.options[(si + 1) % action.options.length];
      }
      renderWidgetOnly();
    }
  }

  function evaluateCondition(condition, depth, budget){
    if (!condition || typeof condition !== "object" || Array.isArray(condition) || depth > 8 || budget.remaining <= 0) return false;
    budget.remaining -= 1;
    var snap = state.snap || {};
    var op = condition.op;
    var key = typeof condition.key === "string" ? condition.key : "";
    if (op === "exists") {
      return ["strings", "numbers", "stringArrays", "numberArrays", "timestamps", "checklists"].some(function(field){
        return snap[field] && Object.prototype.hasOwnProperty.call(snap[field], key);
      });
    }
    if (op === "stringEquals") return !!snap.strings && snap.strings[key] === condition.value;
    if (op === "numberAtLeast") return !!snap.numbers && Number.isFinite(Number(snap.numbers[key])) && Number(snap.numbers[key]) >= condition.value;
    if (op === "numberAtMost") return !!snap.numbers && Number.isFinite(Number(snap.numbers[key])) && Number(snap.numbers[key]) <= condition.value;
    if (op === "allOf" || op === "anyOf") {
      if (!Array.isArray(condition.conditions) || condition.conditions.length < 2 || condition.conditions.length > 6) return false;
      var results = condition.conditions.map(function(child){ return evaluateCondition(child, depth + 1, budget); });
      return op === "allOf" ? results.every(Boolean) : results.some(Boolean);
    }
    if (op === "not") return !evaluateCondition(condition.condition, depth + 1, budget);
    return false;
  }

  function renderNode(node, depth, components, componentStack){
    if (!node || typeof node !== "object" || depth > 8) return document.createDocumentFragment();
    var t = node.type;

    if (t === "component") {
      var name = typeof node.name === "string" ? node.name : "";
      var definition = components && components[name];
      componentStack = componentStack || [];
      if (!definition || componentStack.indexOf(name) !== -1 || componentStack.length >= 6) return document.createDocumentFragment();
      return renderNode(definition, depth + 1, components, componentStack.concat(name));
    }

    if (t === "when") {
      var expressionBudget = { remaining: 32 };
      var branch = evaluateCondition(node.condition, 1, expressionBudget) ? node.show : node.otherwise;
      return branch ? renderNode(branch, depth + 1, components, componentStack) : document.createDocumentFragment();
    }

    if (t === "familyFilter") {
      if (Array.isArray(node.families) && node.families.length && node.families.indexOf(state.family) === -1) {
        return document.createDocumentFragment();
      }
      return renderNode(node.child, depth + 1, components, componentStack);
    }

    if (t === "vStack" || t === "hStack" || t === "zStack" || t === "grid") {
      var box = el("div", "wn-" + t);
      var rawGap = node.spacing !== undefined && node.spacing !== null ? Number(node.spacing) : 6;
      var gap = Math.min(20, Math.max(0, state.family === "small" ? rawGap * 0.75 : rawGap));
      box.style.gap = gap + "px";
      if (t === "vStack") {
        box.style.alignItems = node.alignment === "center" ? "center" : (node.alignment === "trailing" ? "flex-end" : "stretch");
      } else if (t === "hStack") {
        box.style.alignItems = node.alignment === "top" ? "flex-start" : (node.alignment === "bottom" ? "flex-end" : "center");
      } else if (t === "grid") {
        var cols = Math.min(4, Math.max(1, Number(node.columns || 2)));
        box.style.gridTemplateColumns = "repeat(" + cols + ", minmax(0, 1fr))";
      }
      if (node.surfaceColor) {
        box.style.background = "var(--surface)";
        box.style.border = "1px solid var(--border)";
        box.style.borderRadius = "11px";
        box.style.padding = "7px 8px";
      }
      var kids = Array.isArray(node.children) ? node.children : (node.child ? [node.child] : []);
      for (var i = 0; i < kids.length; i++) box.appendChild(renderNode(kids[i], depth + 1, components, componentStack));
      return box;
    }

    if (t === "spacer") return el("div", "wn-spacer");
    if (t === "divider") return el("div", "wn-divider");

    if (t === "text") {
      var style = node.style || node.textStyle || "body";
      var tx = el("div", "wn-text wn-t-" + style, readText(node));
      if (node.color) tx.style.color = clr(node.color);
      if (node.maxLines) {
        tx.style.display = "-webkit-box";
        tx.style.webkitLineClamp = String(node.maxLines);
        tx.style.webkitBoxOrient = "vertical";
        tx.style.overflow = "hidden";
      }
      return tx;
    }

    if (t === "badge") {
      var bText = (node.bindKey && state.snap && state.snap.strings && state.snap.strings[node.bindKey]) || node.label || readText(node);
      var b = el("span", "wn-badge", bText);
      if (node.color) {
        b.style.background = "color-mix(in srgb, " + clr(node.color) + " 22%, transparent)";
        b.style.color = clr(node.color);
      }
      return b;
    }

    if (t === "deltaBadge") {
      var num = readNum(node.valueBindKey || node.bindKey, 0);
      var sfx = node.suffix || "";
      var pos = num >= 0;
      var dc = pos ? clr(node.positiveColor || "green") : clr(node.negativeColor || "coral");
      var db = el("span", "wn-badge", (pos ? "↗ +" : "↘ ") + fmtNum(num) + sfx);
      db.style.background = "color-mix(in srgb, " + dc + " 20%, transparent)";
      db.style.color = dc;
      return db;
    }

    if (t === "icon") {
      var sym = node.sfSymbol || node.systemName || node.name;
      var ic = el("span", "wn-icon" + (node.chip ? " chip" : ""), symGlyph(sym));
      var sz = Math.min(32, Math.max(11, Number(node.size || 15)));
      ic.style.fontSize = sz + "px";
      if (node.chip) {
        ic.style.width = (sz + 10) + "px";
        ic.style.height = (sz + 10) + "px";
        ic.style.background = "color-mix(in srgb, " + clr(node.color || "accent") + " 22%, transparent)";
      }
      ic.style.color = clr(node.color || "accent");
      return ic;
    }

    if (t === "bulletList") {
      var ul = el("div", "wn-bullets");
      var items = readStrs(node.bindKey || node.itemsKey, Array.isArray(node.fallbackItems) ? node.fallbackItems : ["Item 1", "Item 2"]);
      var lim = Math.min(items.length, state.family === "small" ? 2 : 5);
      for (var bi = 0; bi < lim; bi++) {
        var br = el("div", "wn-bullet-row");
        br.appendChild(el("span", "wn-dot"));
        br.appendChild(el("span", "wn-bullet-tx", items[bi]));
        ul.appendChild(br);
      }
      return ul;
    }

    if (t === "progressBar") {
      var pv = readNum(node.valueBindKey || node.valueKey, 0);
      var pg = Math.max(0.01, readNum(node.goalBindKey, Number(node.targetValue || node.maxValue || 100)));
      var pct = Math.max(0, Math.min(100, (pv / pg) * 100));
      var wrap = el("div", "wn-pbar-wrap");
      if (node.label) {
        var top = el("div", "wn-pbar-top");
        top.appendChild(el("span", "", node.label));
        top.appendChild(el("span", "", Math.round(pct) + "%"));
        wrap.appendChild(top);
      }
      var tr = el("div", "wn-pbar");
      var fl = el("div", "wn-pbar-fill");
      fl.style.width = pct + "%";
      fl.style.background = clr(node.color || "accent");
      tr.appendChild(fl);
      wrap.appendChild(tr);
      return wrap;
    }

    if (t === "progressRing") {
      var rv = readNum(node.valueBindKey || node.valueKey, 0);
      var rg = Math.max(0.01, readNum(node.goalBindKey, Number(node.targetValue || node.maxValue || 100)));
      var rpct = Math.max(0, Math.min(1, rv / rg));
      var rsz = state.family === "small" ? 50 : 60;
      var stroke = 6;
      var rad = (rsz - stroke) / 2;
      var circ = 2 * Math.PI * rad;
      var rw = el("div", "wn-ring-wrap");
      rw.style.width = rsz + "px"; rw.style.height = rsz + "px";
      var sv = svgEl("svg", { width: rsz, height: rsz, viewBox: "0 0 " + rsz + " " + rsz });
      sv.appendChild(svgEl("circle", { cx: rsz/2, cy: rsz/2, r: rad, fill: "none", stroke: "var(--surface)", "stroke-width": stroke }));
      sv.appendChild(svgEl("circle", {
        cx: rsz/2, cy: rsz/2, r: rad, fill: "none", stroke: clr(node.color || "accent"),
        "stroke-width": stroke, "stroke-linecap": "round",
        "stroke-dasharray": circ, "stroke-dashoffset": circ * (1 - rpct),
        transform: "rotate(-90 " + (rsz/2) + " " + (rsz/2) + ")"
      }));
      rw.appendChild(sv);
      var center = el("div", "wn-ring-center");
      center.appendChild(el("div", "wn-ring-lbl", Math.round(rpct * 100) + "%"));
      rw.appendChild(center);
      return rw;
    }

    if (t === "gauge") {
      var gv = readNum(node.valueBindKey || node.valueKey, 0);
      var gmin = Number(node.minValue || 0);
      var gmax = Math.max(gmin + 0.01, Number(node.maxValue || 100));
      var gpct = Math.max(0, Math.min(1, (gv - gmin) / (gmax - gmin)));
      var gsz = state.family === "small" ? 50 : 60;
      var gstroke = 6;
      var grad = (gsz - gstroke) / 2;
      var gcirc = 2 * Math.PI * grad;
      var gw = el("div", "wn-ring-wrap");
      gw.style.width = gsz + "px"; gw.style.height = gsz + "px";
      var gsv = svgEl("svg", { width: gsz, height: gsz, viewBox: "0 0 " + gsz + " " + gsz });
      gsv.appendChild(svgEl("circle", { cx: gsz/2, cy: gsz/2, r: grad, fill: "none", stroke: "var(--surface)", "stroke-width": gstroke }));
      gsv.appendChild(svgEl("circle", { cx: gsz/2, cy: gsz/2, r: grad, fill: "none", stroke: clr(node.color || "accent"), "stroke-width": gstroke, "stroke-linecap": "round", "stroke-dasharray": gcirc, "stroke-dashoffset": gcirc * (1 - gpct), transform: "rotate(-90 " + (gsz/2) + " " + (gsz/2) + ")" }));
      gw.appendChild(gsv);
      var gc = el("div", "wn-ring-center");
      gc.appendChild(el("div", "wn-ring-lbl", fmtNum(gv)));
      if (node.unitLabel) gc.appendChild(el("div", "wn-ring-unit", node.unitLabel));
      gw.appendChild(gc);
      return gw;
    }

    if (t === "activityRings") {
      var asz = Math.min(84, Math.max(46, Number(node.size || 62)));
      var aw = el("div", "wn-ring-wrap");
      aw.style.width = asz + "px"; aw.style.height = asz + "px";
      var asv = svgEl("svg", { width: asz, height: asz, viewBox: "0 0 62 62" });
      var rings = Array.isArray(node.rings) && node.rings.length ? node.rings : [
        { valueBindKey: "", goalBindKey: "", color: "coral" },
        { valueBindKey: "", goalBindKey: "", color: "lime" },
        { valueBindKey: "", goalBindKey: "", color: "cyan" }
      ];
      var radii = [26, 19, 12];
      for (var ri = 0; ri < Math.min(3, rings.length); ri++) {
        var rSpec = rings[ri];
        var rv2 = readNum(rSpec.valueBindKey, 0.72 * 100);
        var rg2 = Math.max(0.01, readNum(rSpec.goalBindKey, 100));
        var rp2 = Math.max(0.06, Math.min(1, rv2 / rg2));
        var rc = 2 * Math.PI * radii[ri];
        asv.appendChild(svgEl("circle", { cx: 31, cy: 31, r: radii[ri], fill: "none", stroke: "var(--surface)", "stroke-width": 5 }));
        asv.appendChild(svgEl("circle", { cx: 31, cy: 31, r: radii[ri], fill: "none", stroke: clr(rSpec.color || "accent"), "stroke-width": 5, "stroke-linecap": "round", "stroke-dasharray": rc, "stroke-dashoffset": rc * (1 - rp2), transform: "rotate(-90 31 31)" }));
      }
      aw.appendChild(asv);
      return aw;
    }

    if (t === "barChart") {
      var vals = readNums(node.valuesBindKey || node.valuesKey, [4, 7, 5, 9, 6, 8]);
      var labels = readStrs(node.labelsBindKey || node.labelsKey, []);
      var maxBars = Math.min(vals.length, Number(node.maxBars || (state.family === "small" ? 5 : 8)));
      var sliceVals = vals.slice(-maxBars);
      var sliceLabels = labels.slice(-maxBars);
      var bmax = Math.max.apply(null, sliceVals.concat([1]));
      var bc = el("div", "wn-bars");
      bc.style.height = (state.family === "large" ? 86 : 50) + "px";
      for (var bci = 0; bci < sliceVals.length; bci++) {
        var col = el("div", "wn-bar-col");
        var bar = el("div", "wn-bar");
        bar.style.height = Math.max(10, Math.round((sliceVals[bci] / bmax) * 100)) + "%";
        var bCol = (node.barColors && node.barColors[bci]) ? clr(node.barColors[bci]) :
          ((bci === sliceVals.length - 1 && node.highlightColor) ? clr(node.highlightColor) : clr(node.color || "accent"));
        bar.style.background = (bci === sliceVals.length - 1) ? bCol : ("color-mix(in srgb, " + bCol + " 60%, transparent)");
        col.appendChild(bar);
        if (sliceLabels[bci]) col.appendChild(el("span", "wn-bar-lbl", sliceLabels[bci]));
        bc.appendChild(col);
      }
      return bc;
    }

    if (t === "sparkline") {
      var svs = readNums(node.valuesBindKey || node.valuesKey, [3, 5, 4, 7, 6, 9, 8]);
      var smin = Math.min.apply(null, svs), smax = Math.max.apply(null, svs);
      var span = Math.max(0.01, smax - smin);
      var w = 160, h = Math.min(84, Math.max(26, Number(node.height || 40))), pts = [];
      for (var si = 0; si < svs.length; si++) {
        var x = (si / Math.max(1, svs.length - 1)) * (w - 4) + 2;
        var y = h - 4 - ((svs[si] - smin) / span) * (h - 8);
        pts.push(x.toFixed(1) + "," + y.toFixed(1));
      }
      var sp = el("div", "wn-spark"); sp.style.height = h + "px";
      var ssvg = svgEl("svg", { viewBox: "0 0 " + w + " " + h, preserveAspectRatio: "none" });
      if (node.filled !== false) ssvg.appendChild(svgEl("polygon", { points: "2," + h + " " + pts.join(" ") + " " + (w-2) + "," + h, fill: clr(node.color || "accent"), opacity: "0.22" }));
      ssvg.appendChild(svgEl("polyline", { points: pts.join(" "), fill: "none", stroke: clr(node.color || "accent"), "stroke-width": 2.4, "stroke-linecap": "round", "stroke-linejoin": "round" }));
      sp.appendChild(ssvg);
      return sp;
    }

    if (t === "dotMatrix") {
      var dm = el("div", "wn-dots");
      var total = Math.min(28, Math.max(4, Number(node.totalDots || 14)));
      var filled = Math.max(0, Math.round(readNum(node.completedBindKey, 5)));
      for (var di = 0; di < total; di++) {
        var d = el("span", "wn-dm-cell");
        if (di < filled) d.style.background = clr(node.color || "accent");
        dm.appendChild(d);
      }
      return dm;
    }

    if (t === "heatmap") {
      var hm = el("div", "wn-dots");
      var hcols = Math.min(10, Math.max(4, Number(node.columns || 7)));
      hm.style.gridTemplateColumns = "repeat(" + hcols + ", 1fr)";
      var hvals = readNums(node.valuesBindKey, [0,1,2,3,1,2,0,3,2,1,2,3,1,0]);
      var hmax = Math.max(1, Number(node.maxIntensity || Math.max.apply(null, hvals.concat([1]))));
      for (var hi = 0; hi < Math.min(28, hvals.length); hi++) {
        var hc = el("span", "wn-dm-cell");
        var op = Math.max(0.08, Math.min(1, hvals[hi] / hmax));
        if (hvals[hi] > 0) { hc.style.background = clr(node.color || "accent"); hc.style.opacity = String(op.toFixed(2)); }
        hm.appendChild(hc);
      }
      return hm;
    }

    if (t === "stackedBar") {
      var sbw = el("div", "wn-pbar-wrap");
      var stb = el("div", "wn-pbar");
      stb.style.height = Math.min(18, Math.max(6, Number(node.height || 10))) + "px";
      stb.style.display = "flex";
      var segs = Array.isArray(node.segments) ? node.segments : [];
      var stot = segs.reduce(function(a, sg){ return a + Math.max(0, readNum(sg.valueBindKey, Number(sg.value || 1))); }, 0) || 1;
      for (var sti = 0; sti < segs.length; sti++) {
        var sItem = segs[sti];
        var svv = Math.max(0, readNum(sItem.valueBindKey, Number(sItem.value || 1)));
        var seg = el("div", "");
        seg.style.width = ((svv / stot) * 100) + "%";
        seg.style.background = clr(sItem.color || "accent");
        seg.style.height = "100%";
        stb.appendChild(seg);
      }
      sbw.appendChild(stb);
      return sbw;
    }

    if (t === "weekStrip") {
      var ws = el("div", "wn-week");
      var days = ["M","T","W","T","F","S","S"];
      var active = Math.min(6, Math.max(0, (new Date().getDay() + 6) % 7));
      for (var wi = 0; wi < 7; wi++) {
        var wd = el("div", "wn-wday" + (wi === active ? " active" : ""), days[wi]);
        if (wi === active) wd.style.background = clr(node.color || "accent");
        ws.appendChild(wd);
      }
      return ws;
    }

    if (t === "miniCalendar") {
      var mc = el("div", "wn-cal");
      var today = new Date().getDate();
      var count = state.family === "large" ? 28 : 14;
      for (var mci = 1; mci <= count; mci++) {
        var cell = el("span", "wn-cal-d" + (mci === (today % count || count) ? " active" : ""), String(mci));
        if (mci === (today % count || count)) cell.style.background = clr(node.color || "accent");
        mc.appendChild(cell);
      }
      return mc;
    }

    if (t === "relativeDate") {
      var raw = (state.snap && state.snap.timestamps && state.snap.timestamps[node.timestampBindKey]) || node.fallbackText || "Soon";
      var txrd = el("div", "wn-text wn-t-headline", String(raw).indexOf("T") > 0 ? "Soon" : raw);
      if (node.color) txrd.style.color = clr(node.color);
      return txrd;
    }

    if (t === "scoreGrid") {
      var sg = el("div", "wn-score");
      var tiles = [];
      if (node.left) tiles.push(node.left);
      if (node.right) tiles.push(node.right);
      for (var sgi = 0; sgi < tiles.length; sgi++) {
        var tile = tiles[sgi];
        var sgc = el("div", "wn-score-cell");
        sgc.appendChild(el("span", "wn-score-v", readNum(tile.valueBindKey, tile.fallbackValue || 0)));
        sgc.appendChild(el("span", "wn-score-l", tile.label || ""));
        sg.appendChild(sgc);
      }
      return sg;
    }

    if (t === "checklist") {
      var ik = node.itemsBindKey || node.itemsKey;
      var cl = el("div", "wn-checklist");
      var list = (state.snap && state.snap.checklists && state.snap.checklists[ik]) || [];
      var clim = Math.min(list.length, state.family === "small" ? 2 : (state.family === "large" ? 6 : 3));
      for (var ci = 0; ci < clim; ci++) {
        (function(idx, item){
          var row = el("button", "wn-check-row" + (item.done ? " done" : ""));
          row.type = "button";
          var chk = el("span", "wn-chk", item.done ? "✓" : "");
          if (item.done && node.checkedColor) { chk.style.background = clr(node.checkedColor); chk.style.borderColor = clr(node.checkedColor); }
          row.appendChild(chk);
          row.appendChild(el("span", "wn-chk-tx", item.title || item.label || "Task"));
          row.addEventListener("click", function(){ applyAction({ type: "toggleChecklistItem", itemsKey: ik, itemIndex: idx }); });
          cl.appendChild(row);
        })(ci, list[ci]);
      }
      return cl;
    }

    if (t === "stepper") {
      var ck = node.counterKey || node.valueKey;
      var sw = el("div", "wn-stepper-row");
      if (node.label) sw.appendChild(el("span", "wn-step-label", node.label));
      var st = el("div", "wn-stepper");
      var dec = el("button", "wn-step-btn", "−"); dec.type = "button";
      var cur = readNum(ck, 0);
      var unit = node.unitLabel || node.unit || "";
      var lbl = el("span", "wn-step-val", fmtNum(cur) + (unit ? " " + unit : ""));
      var inc = el("button", "wn-step-btn accent", "+"); inc.type = "button";
      inc.style.background = clr(node.color || "accent");
      var step = Number(node.step || 1);
      dec.addEventListener("click", function(){ applyAction({ type: "incrementCounter", counterKey: ck, step: -step, minValue: node.minValue }); });
      inc.addEventListener("click", function(){ applyAction({ type: "incrementCounter", counterKey: ck, step: step, maxValue: node.maxValue }); });
      st.appendChild(dec); st.appendChild(lbl); st.appendChild(inc);
      sw.appendChild(st);
      return sw;
    }

    if (t === "quickAddRow") {
      var qk = node.counterKey || node.valueKey;
      var qa = el("div", "wn-quickadd");
      var amts = Array.isArray(node.amounts) ? node.amounts : [1, 2, 5];
      var qu = node.unitLabel ? (" " + node.unitLabel) : "";
      for (var qi = 0; qi < Math.min(4, amts.length); qi++) {
        (function(amt){
          var qbtn = el("button", "wn-qbtn", "+" + fmtNum(amt) + (state.family === "small" ? "" : qu));
          qbtn.type = "button";
          qbtn.style.background = "color-mix(in srgb, " + clr(node.color || "accent") + " 20%, transparent)";
          qbtn.style.borderColor = "color-mix(in srgb, " + clr(node.color || "accent") + " 35%, transparent)";
          qbtn.addEventListener("click", function(){
            applyAction({ type: "incrementCounter", counterKey: qk, step: Number(amt), maxValue: node.maxValue });
          });
          qa.appendChild(qbtn);
        })(amts[qi]);
      }
      return qa;
    }

    if (t === "actionButton") {
      var isUndo = node.style === "undoPill" || (node.action && node.action.type === "undoCounter");
      var btn = el("button", "wn-btn" + (isUndo ? " undo" : (node.style === "primary" ? " prom" : "")), node.label || "Action");
      btn.type = "button";
      if (node.style === "primary") btn.style.background = clr(node.color || "accent");
      btn.addEventListener("click", function(){ applyAction(node.action); });
      return btn;
    }

    if (t === "toggleButton") {
      var tk = node.stateKey;
      var isOn = state.snap && state.snap.strings && (state.snap.strings[tk] === "true" || state.snap.strings[tk] === "on" || state.snap.strings[tk] === "1");
      var tb = el("button", "wn-btn prom", isOn ? (node.onLabel || node.label || "On") : (node.offLabel || node.label || "Off"));
      tb.type = "button";
      tb.style.background = clr(isOn ? (node.onColor || "green") : (node.offColor || "muted"));
      tb.addEventListener("click", function(){ applyAction({ type: "toggleFlag", flagKey: tk }); });
      return tb;
    }

    if (t === "refreshButton") {
      var rb = el("button", "wn-btn undo", "↻ " + (node.label || "Refresh"));
      rb.type = "button";
      return rb;
    }

    if (t === "statePicker") {
      var spk = el("div", "wn-quickadd");
      var sopts = Array.isArray(node.options) ? node.options : [];
      var curS = state.snap && state.snap.strings ? state.snap.strings[node.stateKey] : sopts[0];
      for (var spi = 0; spi < Math.min(4, sopts.length); spi++) {
        (function(o){
          var sb = el("button", "wn-chip" + (o === curS ? " active" : ""), String(o));
          sb.type = "button";
          if (o === curS) sb.style.background = clr(node.color || "accent");
          sb.addEventListener("click", function(){ applyAction({ type: "setState", stateKey: node.stateKey, value: o }); });
          spk.appendChild(sb);
        })(sopts[spi]);
      }
      return spk;
    }

    if (t === "qrCode") return el("div", "wn-placeholder", "▦ QR");
    if (t === "mapSnapshot") return el("div", "wn-placeholder", "🗺 " + (node.label || "Map"));
    if (t === "image") return el("div", "wn-placeholder", symGlyph(node.fallbackSymbol || "photo"));

    return document.createDocumentFragment();
  }

  function applyScale(){
    var mount = document.getElementById("widgetMount");
    var sizer = document.getElementById("widgetSizer");
    var card = sizer && sizer.firstElementChild;
    if (!mount || !sizer || !card) return;
    var ref = REF_SIZES[state.family] || REF_SIZES.medium;
    var availW = Math.max(120, mount.clientWidth || 360);
    var maxH = STANDALONE ? 420 : (state.family === "large" ? 320 : 210);
    var scaleW = state.family === "small" ? Math.min(1.15, availW / ref.w) : (availW / ref.w);
    var scaleH = maxH / ref.h;
    var scale = Math.max(0.4, Math.min(scaleW, scaleH));
    sizer.style.width = Math.round(ref.w * scale) + "px";
    sizer.style.height = Math.round(ref.h * scale) + "px";
    sizer.style.transform = "";
    card.style.width = ref.w + "px";
    card.style.height = ref.h + "px";
    card.style.transform = "scale(" + scale.toFixed(4) + ")";
    card.style.transformOrigin = "top left";
  }

  function renderWidgetOnly(){
    var sizer = document.getElementById("widgetSizer");
    if (!sizer || !state.payload) return;
    var spec = state.payload.spec || {};
    var th = THEMES[spec.surfaceTheme] || THEMES.cobalt;
    var endTh = spec.backgroundGradientTo ? (THEMES[spec.backgroundGradientTo] || null) : null;
    var bgEnd = endTh ? endTh.bg : (th.end || th.bg);
    var bg = "linear-gradient(135deg, " + th.bg + ", " + bgEnd + ")";

    var card = document.createElement("div");
    card.className = "awm-widget fam-" + state.family;
    card.style.background = bg;
    card.style.setProperty("--fg", th.fg);
    card.style.setProperty("--muted", th.muted);
    card.style.setProperty("--accent", spec.accentColor ? clr(spec.accentColor, th.accent) : th.accent);
    card.style.setProperty("--surface", th.surface);
    card.style.setProperty("--border", th.border);
    card.style.fontFamily = FONTS[spec.fontDesign] || FONTS.system;
    card.style.color = th.fg;

    if (spec.rootNode) {
      card.appendChild(renderNode(spec.rootNode, 0, spec.components || {}, []));
    } else {
      card.appendChild(el("div", "wn-text wn-t-headline", state.payload.title || "Custom Widget"));
    }
    sizer.innerHTML = "";
    sizer.appendChild(card);

    var ref = REF_SIZES[state.family] || REF_SIZES.medium;
    var famBadge = document.getElementById("famLabel");
    if (famBadge) famBadge.textContent = th.label + " · " + ref.label;
    var titleEl = document.getElementById("widgetTitle");
    if (titleEl) titleEl.textContent = state.payload.title || spec.title || "Custom Widget";

    applyScale();
    notifyHeight();
  }

  function setPayload(p){
    if (!p || !p.spec) return;
    state.payload = p;
    state.snap = cloneSnap(p.initialSnapshot || {});
    state.undo = [];
    state.family = (p.spec.preferredFamily === "small" || p.spec.preferredFamily === "large") ? p.spec.preferredFamily : "medium";
    document.getElementById("loading").style.display = "none";
    document.getElementById("previewRoot").style.display = "block";

    var openBtn = document.getElementById("openBtn");
    var copyBtn = document.getElementById("copyBtn");
    var targetUrl = STANDALONE ? (p.deep_link || ("aiwidgetmaker://import?id=" + encodeURIComponent(p.id || ""))) : (p.import_url || "");
    if (openBtn && targetUrl) {
      openBtn.setAttribute("href", targetUrl);
      openBtn.onclick = function(ev){
        if (!STANDALONE) {
          if (window.openai && typeof window.openai.openExternal === "function") {
            ev.preventDefault(); window.openai.openExternal({ href: targetUrl }); return;
          }
          try {
            window.parent.postMessage({ jsonrpc: "2.0", id: 99, method: "ui/open-link", params: { url: targetUrl } }, "*");
          } catch (e) {}
        }
      };
    }
    if (copyBtn && p.import_url) {
      copyBtn.onclick = async function(){
        try { await navigator.clipboard.writeText(p.import_url); copyBtn.textContent = "Copied!"; }
        catch (e) { window.prompt("Copy widget link:", p.import_url); }
        setTimeout(function(){ copyBtn.textContent = "Copy Link"; }, 1800);
      };
    }

    var sizes = document.querySelectorAll(".sz-btn");
    sizes.forEach(function(b){
      b.classList.toggle("active", b.getAttribute("data-fam") === state.family);
      b.onclick = function(){
        state.family = b.getAttribute("data-fam");
        sizes.forEach(function(x){ x.classList.toggle("active", x === b); });
        renderWidgetOnly();
      };
    });

    renderWidgetOnly();
  }

  function notifyHeight(){
    if (STANDALONE) return;
    try {
      var sh = document.querySelector(".shell");
      var h = Math.max(240, (sh ? sh.offsetHeight + 16 : document.body.scrollHeight));
      window.parent.postMessage({ jsonrpc: "2.0", method: "ui/notifications/size-changed", params: { height: h } }, "*");
    } catch (e) {}
  }

  function extractFromResult(res){
    if (!res) return null;
    if (res.structuredContent && res.structuredContent.spec) return res.structuredContent;
    if (res.spec) return res;
    if (Array.isArray(res.content) && res.content[0] && res.content[0].text) {
      try { var j = JSON.parse(res.content[0].text); if (j && j.spec) return j; } catch (e) {}
    }
    return null;
  }

  function postParent(msg){
    if (STANDALONE || !window.parent || window.parent === window) return;
    try { window.parent.postMessage(msg, "*"); } catch (e) {}
  }

  window.addEventListener("resize", applyScale);
  if (typeof ResizeObserver !== "undefined") {
    var mountEl = document.getElementById("widgetMount");
    if (mountEl) new ResizeObserver(applyScale).observe(mountEl);
  }

  // Channel 1: Embedded data (/open/:id standalone card)
  var initEl = document.getElementById("initial-data");
  if (initEl && initEl.textContent) {
    try { setPayload(JSON.parse(initEl.textContent)); } catch (e) {}
  }

  // Channel 2: OpenAI Apps SDK (window.openai)
  if (window.openai && window.openai.toolOutput) {
    var oai = extractFromResult(window.openai.toolOutput);
    if (oai) setPayload(oai);
  }
  window.addEventListener("openai:set_globals", function(ev){
    var g = ev && ev.detail && ev.detail.globals;
    if (g && g.toolOutput) {
      var o = extractFromResult(g.toolOutput);
      if (o) setPayload(o);
    }
  });

  // Channel 3: MCP Apps JSON-RPC postMessage bridge
  // Full required handshake: ui/initialize -> host result -> ui/notifications/initialized -> tool-result
  var initializedSent = false;
  window.addEventListener("message", function(ev){
    var d = ev && ev.data;
    if (!d || typeof d !== "object") return;

    // Reply to ui/initialize response so host does not time out waiting for initialized notification
    if (d.id === 1 && (d.result !== undefined || d.error !== undefined) && !initializedSent) {
      initializedSent = true;
      postParent({ jsonrpc: "2.0", method: "ui/notifications/initialized", params: {} });
      notifyHeight();
      return;
    }

    // Respond to host pings / teardown requests
    if (d.method === "ping" && d.id !== undefined) {
      postParent({ jsonrpc: "2.0", id: d.id, result: {} });
      return;
    }
    if (d.method === "ui/resource-teardown" && d.id !== undefined) {
      postParent({ jsonrpc: "2.0", id: d.id, result: {} });
      return;
    }

    if (d.method === "ui/notifications/tool-result" || d.method === "ui/notifications/tool-input") {
      var p = extractFromResult(d.params);
      if (p) setPayload(p);
    } else if (d.result && d.result.structuredContent) {
      var rp = extractFromResult(d.result);
      if (rp) setPayload(rp);
    }
  });

  if (!STANDALONE && window.parent && window.parent !== window) {
    postParent({
      jsonrpc: "2.0", id: 1, method: "ui/initialize",
      params: {
        appInfo: { name: "ai-widget-maker-preview", version: "1.2.0" },
        appCapabilities: {},
        protocolVersion: "2026-01-26"
      }
    });
  }
})();
