// Play Machine Launcher UI — lightweight Big Picture presentation with minimal
// DOM/GPU overhead and anti-panic guard hook ("Forzar arranque").
(function () {
  'use strict';
  var output = document.getElementById('console');
  if (!output || document.getElementById('loader')) return;

  function el(tag, id, parent, text) {
    var node = document.createElement(tag);
    if (id) node.id = id;
    if (text) node.textContent = text;
    if (parent) parent.appendChild(node);
    return node;
  }

  var loader = el('main', 'loader', document.body);

  var brandBar = el('header', 'brandBar', loader);
  var svgNS = 'http://www.w3.org/2000/svg';
  var svg = document.createElementNS(svgNS, 'svg');
  svg.setAttribute('id', 'brandLogo');
  svg.setAttribute('viewBox', '0 0 1200 1200');
  svg.setAttribute('aria-hidden', 'true');
  [
    ['rect', { x: 244, y: 206, width: 712, height: 488, rx: 94, fill: '#f2f5fa' }],
    ['rect', { x: 244, y: 750, width: 712, height: 244, rx: 75, fill: '#f2f5fa' }],
    ['rect', { x: 356, y: 844, width: 338, height: 56, rx: 28, fill: '#0b0e14' }],
    ['circle', { cx: 806, cy: 871, r: 37.5, fill: '#0b0e14' }]
  ].forEach(function (spec) {
    var shape = document.createElementNS(svgNS, spec[0]);
    for (var k in spec[1]) shape.setAttribute(k, String(spec[1][k]));
    svg.appendChild(shape);
  });
  brandBar.appendChild(svg);

  var brandText = el('div', null, brandBar);
  el('div', 'brandTitle', brandText, 'Play Machine');
  el('div', 'brandSub', brandText, 'PS5 Linux Boot · PMCH00001 (:18183)');

  // Anti-kernel-panic warning banner + manual override button
  var guardPanel = el('section', 'guardPanel', loader);
  el('div', 'guardTitle', guardPanel, 'Entorno ya activo — arranque pausado');
  var guardText = el('div', 'guardText', guardPanel,
    'Jailbreak ya activo — reinicia la PS5 para arrancar Linux limpio sin kstuff.');
  var guardActions = el('div', 'guardActions', guardPanel);
  var forceBtn = el('button', 'forceBootBtn', guardActions, 'Forzar arranque');
  forceBtn.type = 'button';
  var forceHint = el('span', 'forceBootHint', guardActions,
    'Envía ps5-linux-loader.elf directo a 127.0.0.1:9021 (solo si no cargaste kstuff).');

  var progress = el('div', 'progressContainer', loader);
  progress.setAttribute('role', 'progressbar');
  progress.setAttribute('aria-valuemin', '0');
  progress.setAttribute('aria-valuemax', '100');
  var track = el('div', 'progressTrack', progress);
  var bar = el('div', 'progressBar', track);
  var label = el('div', 'progressLabel', progress);

  var wrapper = el('div', 'logWrapper', loader);
  wrapper.appendChild(output);

  var config = window.PMCH_PAGE || {};
  var footer = el('footer', 'footer', document.body);
  el('div', 'buildInfo', footer, 'Play Machine' +
    (config.version ? ' v' + config.version : '') +
    (config.buildTime ? ' · ' + config.buildTime : ''));
  el('div', 'sourceInfo', footer,
    'Créditos: Edigax/PS5-LiteJB · itsPLK · ufm42 · ps5-linux · ps5-payload-dev');

  var percent = 0;
  var finished = false;
  var sent = false;

  function update(next, message, state) {
    percent = Math.max(percent, next);
    bar.style.width = percent + '%';
    label.textContent = message;
    progress.setAttribute('aria-valuenow', String(percent));
    progress.setAttribute('aria-valuetext', message);
    progress.setAttribute('data-state', state || 'running');
  }
  update(5, 'Iniciando Play Machine…');

  // Bridge invoked by payloads/autoloader.js when :9021 or uid==0 is detected
  window.PlayMachineGuard = {
    pause: function (opts) {
      var canForce = !!(opts && opts.canForce);
      guardPanel.className = 'visible';
      guardText.textContent = (opts && opts.message) ||
        'Jailbreak ya activo — reinicia la PS5 para arrancar Linux limpio sin kstuff.';
      forceBtn.disabled = !canForce;
      forceHint.textContent = canForce
        ? 'Envía ps5-linux-loader.elf directo a 127.0.0.1:9021 (solo si no cargaste kstuff).'
        : 'elfldr no responde en 127.0.0.1:9021; reinicia la PS5 en frío.';
      update(40, 'Pausado: reinicia la PS5 o pulsa Forzar arranque.', 'warn');
      if (canForce) {
        try { forceBtn.focus(); } catch (e) { }
      }
      forceBtn.onclick = function () {
        if (!canForce || forceBtn.disabled) return;
        forceBtn.disabled = true;
        forceBtn.textContent = 'Enviando loader…';
        update(80, 'Forzando envío de ps5-linux-loader.elf a :9021…', 'running');
        if (opts && typeof opts.onForce === 'function') opts.onForce();
      };
    }
  };

  function readLine(line) {
    var text = line.textContent || '';
    var error = /(?:^|\s)log-(?:error|minus)(?:\s|$)/.test(line.className);
    var summary = /queue finished: \d+\/\d+ completed, (\d+) failed/.exec(text);
    if (summary) {
      finished = true;
      if (Number(summary[1]) !== 0) update(percent, 'Error en arranque. Revisa el log.', 'error');
      else update(100, sent ? 'ps5-linux-loader enviado — arrancando Linux…' : 'Finalizado.', 'done');
      return;
    }
    if (/queue stopped:/.test(text)) {
      finished = true;
      if (error) update(percent, 'Detenido con error. Revisa el log.', 'error');
      else update(percent, 'Arranque detenido por seguridad.', 'warn');
      return;
    }
    if (/already active on 127\.0\.0\.1:9021|already jailbroken \(uid 0\)/i.test(text)) {
      guardPanel.className = 'visible';
      forceBtn.style.display = 'none';
      forceHint.textContent = 'Reinicia la PS5 en frío (sin kstuff) y abre Play Machine para arrancar Linux limpio.';
      update(100, 'Entorno ya activo — reinicia la PS5 para arrancar Linux limpio.', 'warn');
      return;
    }
    if (error) {
      update(percent, 'Ocurrió un error. Revisa el log.', 'error');
      return;
    }
    if (finished) return;
    if (/Autoload: sent \d+ bytes/.test(text)) {
      sent = true;
      update(98, 'Loader enviado — transfiriendo a Linux…');
    } else if (/Staging and sending|Autoload: staging/i.test(text)) {
      update(92, 'Preparando ps5-linux-loader.elf…');
    } else if (/completed|Created bin thread|we are root/i.test(text)) {
      update(85, 'Entorno listo, conectando con :9021…');
    } else if (/Achieved|PASS/i.test(text)) {
      update(65, 'Inicializando entorno del sistema…');
    } else if (/userland ready|Achieved ROP/i.test(text)) {
      update(30, 'Motor WebKit listo…');
    } else if (/Starting Wobkot/i.test(text)) {
      update(12, 'Iniciando motor WebKit…');
    }
  }

  var observer = new MutationObserver(function (records) {
    var changed = [];
    function remember(node) {
      if (node.nodeType !== 1) node = node.parentNode;
      while (node && node.parentNode !== output) node = node.parentNode;
      if (node && changed.indexOf(node) < 0) changed.push(node);
    }
    records.forEach(function (record) {
      if (record.target === output) {
        for (var i = 0; i < record.addedNodes.length; i++) remember(record.addedNodes[i]);
      } else remember(record.target);
    });
    changed.forEach(readLine);
    while (output.children.length > 60) output.removeChild(output.firstElementChild);
    wrapper.scrollTop = wrapper.scrollHeight;
  });
  observer.observe(output, {
    childList: true,
    subtree: true,
    characterData: true,
    attributes: true,
    attributeFilter: ['class']
  });
})();
