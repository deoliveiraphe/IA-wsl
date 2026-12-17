/* Aba "Uso" do Omnigent (ia-wsl). Roda no iframe sandbox da API de extensoes v1.
   Dados: projeto "uso1 ..." publicado pelo coletor (projects.list). Ver README. */
(function () {
  "use strict";
  var B36 = "0123456789abcdefghijklmnopqrstuvwxyz";
  var STALE_S = 15 * 60;
  var POLL_MS = 30000;

  function decodeBlock(tok) {
    if (!tok || tok.length < 2 || tok.slice(1) === "-" || tok.length !== 26) return null;
    var tsMin = parseInt(tok.slice(1, 6), 36);
    var wins = [];
    for (var i = 0; i < 4; i++) {
      var c = tok.slice(6 + i * 5, 11 + i * 5);
      if (c === "zz000") { wins.push(null); continue; }
      var pct = parseInt(c.slice(0, 2), 36), off = parseInt(c.slice(2), 36);
      if (isNaN(pct) || isNaN(off)) { wins.push(null); continue; }
      wins.push({ pct: Math.min(100, pct), reset: tsMin * 60 + off * 60 });
    }
    if (isNaN(tsMin)) return null;
    return { ts: tsMin * 60, w: wins };
  }

  function decode(name) {
    if (typeof name !== "string") return null;
    var p = name.split(" ");
    if (p.length !== 4 || p[0] !== "uso1") return null;
    return { claude: decodeBlock(p[1]), codex: decodeBlock(p[2]), agy: decodeBlock(p[3]) };
  }

  function findSnapshot(projects) {
    if (!Array.isArray(projects)) return { found: false };
    for (var i = 0; i < projects.length; i++) {
      var n = projects[i] && projects[i].name;
      if (typeof n === "string" && n.indexOf("uso1 ") === 0) {
        var d = decode(n);
        if (d) return { found: true, data: d };
      }
    }
    return { found: false };
  }

  if (typeof module !== "undefined" && module.exports) {
    module.exports = { decode: decode, findSnapshot: findSnapshot };
    return;
  }

  /* ---------- formatacao (pt-BR) ---------- */
  function fmtReset(epoch, now) {
    var d = new Date(epoch * 1000);
    var abs = d.toLocaleString("pt-BR", { weekday: "short", day: "2-digit", month: "2-digit", hour: "2-digit", minute: "2-digit" });
    var s = Math.max(0, epoch - now), h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60);
    var rel = h >= 24 ? Math.floor(h / 24) + " d " + (h % 24) + " h" : h > 0 ? h + " h " + m + " min" : m + " min";
    return { abs: abs, rel: "em " + rel };
  }
  function fmtAge(sec) {
    if (sec < 60) return "agora há pouco";
    var m = Math.floor(sec / 60);
    if (m < 60) return "há " + m + " min";
    var h = Math.floor(m / 60);
    return h < 48 ? "há " + h + " h" : "há " + Math.floor(h / 24) + " d";
  }

  /* ---------- UI ---------- */
  var SOURCES = [
    { key: "claude", title: "Claude Code", rows: [[0, "Sessão (5 h)"], [1, "Semana"]],
      empty: "Sem dados. Abra uma sessão do Claude Code (plano Pro/Max) com a status line do ia-wsl instalada; os limites aparecem após a primeira resposta." },
    { key: "codex", title: "Codex", rows: [[0, "Limite primário (5 h)"], [1, "Limite secundário (semana)"]],
      empty: "Sem dados. Use o Codex (login ChatGPT) para registrar os limites em ~/.codex/sessions." },
    { key: "agy", title: "Antigravity (agy)", rows: [[0, "Gemini · 5 h"], [1, "Gemini · semana"], [2, "Claude e GPT · 5 h"], [3, "Claude e GPT · semana"]],
      empty: "Indisponível: o comando `agy usage` não retornou dados." }
  ];

  function el(tag, cls, text) {
    var e = document.createElement(tag);
    if (cls) e.className = cls;
    if (text != null) e.textContent = text;
    return e;
  }

  function render(root, state) {
    var now = Math.floor(Date.now() / 1000);
    root.textContent = "";
    var page = el("main", "uso");
    var head = el("header", "uso-head");
    head.appendChild(el("h1", null, "Uso dos planos"));
    head.appendChild(el("p", "uso-sub", "Limites de uso por janela, como no /usage. Atualiza a cada 30 s."));
    page.appendChild(head);

    if (state.error) page.appendChild(el("div", "uso-alert", "Não foi possível ler os dados do host: " + state.error));
    else if (!state.found && state.loaded)
      page.appendChild(el("div", "uso-alert", "Coletor de uso não encontrado. Verifique o serviço: systemctl --user status ia-wsl-usage-collector"));

    SOURCES.forEach(function (src) {
      var block = state.data ? state.data[src.key] : null;
      var card = el("section", "uso-card");
      var h = el("div", "uso-card-head");
      h.appendChild(el("h2", null, src.title));
      var age = block ? now - block.ts : null;
      var stale = block && age > STALE_S;
      if (block) h.appendChild(el("span", "uso-age" + (stale ? " warn" : ""), "atualizado " + fmtAge(Math.max(0, age))));
      card.appendChild(h);
      if (stale) card.appendChild(el("div", "uso-warn", "Dado antigo (mais de 15 min): o valor pode não refletir o uso atual."));
      var shown = 0;
      if (block) src.rows.forEach(function (r) {
        var w = block.w[r[0]];
        if (!w) { if (r[0] < 2) { card.appendChild(row(r[1], null, null)); shown++; } return; }
        card.appendChild(row(r[1], w, now)); shown++;
      });
      if (!block) card.appendChild(el("p", "uso-empty", src.empty));
      page.appendChild(card);
    });
    root.appendChild(page);
  }

  function row(label, w, now) {
    var r = el("div", "uso-row");
    var top = el("div", "uso-row-top");
    top.appendChild(el("span", "uso-label", label));
    top.appendChild(el("span", "uso-pct", w ? w.pct + "% usado" : "—"));
    r.appendChild(top);
    var bar = el("div", "uso-bar");
    bar.setAttribute("role", "progressbar");
    bar.setAttribute("aria-label", label);
    bar.setAttribute("aria-valuemin", "0"); bar.setAttribute("aria-valuemax", "100");
    var fill = el("div", "uso-fill " + (w ? (w.pct >= 90 ? "crit" : w.pct >= 70 ? "warn" : "ok") : ""));
    if (w) { fill.style.width = w.pct + "%"; bar.setAttribute("aria-valuenow", String(w.pct)); }
    bar.appendChild(fill);
    r.appendChild(bar);
    var foot = el("div", "uso-reset");
    if (w) { var t = fmtReset(w.reset, now); foot.textContent = "Renova " + t.rel + " (" + t.abs + ")"; }
    else foot.textContent = "Janela sem dado no momento";
    r.appendChild(foot);
    return r;
  }

  /* ---------- protocolo do host (MessagePort) ---------- */
  var ID = globalThis.__OMNIGENT_EXTENSION__;
  var root = document.getElementById("root");
  var state = { loaded: false, found: false, data: null, error: null };
  var port = null, seq = 0, pending = {};

  function send(msg) { port.postMessage(Object.assign({}, ID, { source: "omnigent-extension" }, msg)); }
  function call(method, params) {
    return new Promise(function (resolve, reject) {
      var id = "r" + (++seq);
      pending[id] = { resolve: resolve, reject: reject };
      send({ type: "request", requestId: id, method: method, params: params || {} });
    });
  }
  function setTheme(t) {
    var dark = typeof t === "string" ? /dark|escuro/i.test(t) : false;
    document.documentElement.setAttribute("data-theme", dark ? "dark" : "light");
  }
  function refresh() {
    call("projects.list").then(function (list) {
      var s = findSnapshot(list);
      state = { loaded: true, found: s.found, data: s.found ? s.data : null, error: null };
      render(root, state);
    }, function (e) {
      state = { loaded: true, found: false, data: null, error: (e && e.message) || "falha" };
      render(root, state);
    });
  }

  window.addEventListener("message", function (ev) {
    var m = ev.data;
    if (!m || m.type !== "init" || !ev.ports || !ev.ports[0] || port) return;
    port = ev.ports[0];
    port.onmessage = function (e) {
      var d = e.data;
      if (!d) return;
      if (d.type === "response" && pending[d.requestId]) {
        var p = pending[d.requestId]; delete pending[d.requestId];
        d.error ? p.reject(new Error(d.error.message)) : p.resolve(d.result);
      } else if (d.type === "event" && d.event === "theme.changed") {
        setTheme(d.value && d.value.theme);
      } else if (d.type === "dispose") { clearInterval(timer); }
    };
    port.start();
    send({ type: "ready" });
    call("theme.getCurrent").then(function (r) { setTheme(r && r.theme); }, function () {});
    refresh();
    timer = setInterval(refresh, POLL_MS);
    setInterval(function () { if (state.loaded) render(root, state); }, 30000);
  });
  var timer = null;
  render(root, state);
})();
