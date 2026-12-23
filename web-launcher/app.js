(() => {
  "use strict";

  const I18N = {
    en: {
      subtitle: "PS5 Linux boot interface · CachyOS / SteamOS",
      launch: "Boot Linux",
      launching: "Launching…",
      ready: "Ready — press Boot Linux to start",
      checking: "Checking local upstream loader…",
      missing: "Upstream loader not found. Run web-launcher/setup-upstream.sh first.",
      stage1: "Step 1/3: Initializing upstream PS5-LiteJB module…",
      stage2: "Step 2/3: Handing off to ps5-linux-loader…",
      stage3: "Step 3/3: Boot hook triggered (upstream adapter required).",
      upstreamOk: "upstream: ready",
      upstreamMissing: "upstream: missing",
      credits: "UI & scripts: MIT · Upstream loaders credited separately (Edigax/PS5-LiteJB, ps5-linux-loader)",
      toggle: "ES",
    },
    es: {
      subtitle: "Interfaz de arranque PS5 Linux · CachyOS / SteamOS",
      launch: "Iniciar Linux",
      launching: "Iniciando…",
      ready: "Listo — pulsa Iniciar Linux para arrancar",
      checking: "Comprobando loader upstream local…",
      missing: "No se encontró el loader upstream. Ejecuta web-launcher/setup-upstream.sh primero.",
      stage1: "Paso 1/3: Inicializando módulo upstream PS5-LiteJB…",
      stage2: "Paso 2/3: Transfiriendo control a ps5-linux-loader…",
      stage3: "Paso 3/3: Arranque solicitado (requiere adaptador upstream).",
      upstreamOk: "upstream: listo",
      upstreamMissing: "upstream: faltante",
      credits: "UI y scripts: MIT · Loaders upstream con créditos separados (Edigax/PS5-LiteJB, ps5-linux-loader)",
      toggle: "EN",
    },
  };

  let lang = (navigator.language || "en").toLowerCase().startsWith("es") ? "es" : "en";
  let upstreamReady = false;

  const launchBtn = document.getElementById("launch-btn");
  const launchLabel = document.getElementById("launch-label");
  const launchDot = document.getElementById("launch-dot");
  const statusBar = document.getElementById("status-bar");
  const statusText = document.getElementById("status-text");
  const upstreamState = document.getElementById("upstream-state");
  const langBtn = document.getElementById("lang-btn");

  const t = (key) => I18N[lang][key] || key;

  function applyLang() {
    document.documentElement.lang = lang;
    document.querySelectorAll("[data-i18n]").forEach((el) => {
      const key = el.getAttribute("data-i18n");
      if (key && I18N[lang][key]) el.textContent = t(key);
    });
    langBtn.textContent = t("toggle");
    upstreamState.textContent = upstreamReady ? t("upstreamOk") : t("upstreamMissing");
  }

  function setStatus(message, percent, state = "") {
    statusText.textContent = message;
    statusBar.style.width = `${percent}%`;
    launchDot.className = state ? `launch-dot ${state}` : "launch-dot";
    if (state === "ok") statusBar.style.background = "var(--ok)";
    else if (state === "err") statusBar.style.background = "var(--err)";
    else if (state === "busy") statusBar.style.background = "var(--warn)";
    else statusBar.style.background = "var(--fg)";
  }

  async function probeUpstream() {
    setStatus(t("checking"), 12, "busy");
    try {
      const res = await fetch("./upstream/manifest.json", { cache: "no-store" });
      upstreamReady = res.ok;
    } catch {
      upstreamReady = false;
    }
    upstreamState.textContent = upstreamReady ? t("upstreamOk") : t("upstreamMissing");
    if (upstreamReady) {
      setStatus(t("ready"), 0, "ok");
    } else {
      setStatus(t("missing"), 0, "");
    }
  }

  async function triggerBoot() {
    if (launchBtn.disabled) return;
    launchBtn.disabled = true;
    launchLabel.textContent = t("launching");

    if (!upstreamReady) {
      setStatus(t("missing"), 100, "err");
      launchBtn.disabled = false;
      launchLabel.textContent = t("launch");
      return;
    }

    try {
      setStatus(t("stage1"), 35, "busy");
      await new Promise((r) => setTimeout(r, 450));

      setStatus(t("stage2"), 70, "busy");
      // Integration point for your locally fetched upstream entrypoint:
      // window.PlayMachineAdapter.boot() can be provided by upstream/adapter.js.
      if (window.PlayMachineAdapter && typeof window.PlayMachineAdapter.boot === "function") {
        await window.PlayMachineAdapter.boot({
          onProgress: (msg, pct) => setStatus(msg, pct, "busy"),
        });
      }

      setStatus(t("stage3"), 100, "ok");
    } catch (err) {
      setStatus(err && err.message ? err.message : String(err), 100, "err");
    } finally {
      launchBtn.disabled = false;
      launchLabel.textContent = t("launch");
    }
  }

  langBtn.addEventListener("click", () => {
    lang = lang === "en" ? "es" : "en";
    applyLang();
  });

  launchBtn.addEventListener("click", triggerBoot);

  // Big Picture-style keyboard / DualSense browser navigation
  window.addEventListener("keydown", (ev) => {
    if (ev.key === "Enter" || ev.key === " ") {
      if (document.activeElement === langBtn) return;
      ev.preventDefault();
      triggerBoot();
    }
  });

  applyLang();
  probeUpstream();
})();
