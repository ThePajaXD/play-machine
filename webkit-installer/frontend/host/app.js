// Play Machine PC Host UI — installs PlayMachine_WebKit_vX.Y.Z.elf via User's Guide.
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
  el('div', 'brandTitle', brandText, 'Play Machine — PC Setup Host');
  el('div', 'brandSub', brandText, 'Instalando PMCH00001 (:18183) vía Guía del Usuario');

  var progress = el('div', 'progressContainer', loader);
  var track = el('div', 'progressTrack', progress);
  var bar = el('div', 'progressBar', track);
  var label = el('div', 'progressLabel', progress);

  var wrapper = el('div', 'logWrapper', loader);
  wrapper.appendChild(output);

  var config = window.PMCH_PAGE || {};
  var footer = el('footer', 'footer', document.body);
  el('div', 'buildInfo', footer, 'Play Machine Host' +
    (config.version ? ' v' + config.version : '') +
    (config.buildTime ? ' · ' + config.buildTime : ''));
  el('div', 'sourceInfo', footer, 'Créditos: Edigax/PS5-LiteJB · itsPLK · ufm42 · ps5-linux · ps5-payload-dev');

  var percent = 0;
  var finished = false;
  var sent = false;

  function update(next, message, state) {
    percent = Math.max(percent, next);
    bar.style.width = percent + '%';
    label.textContent = message;
    progress.setAttribute('data-state', state || 'running');
  }
  update(5, 'Iniciando instalador Play Machine…');

  function readLine(line) {
    var text = line.textContent || '';
    var error = /(?:^|\s)log-(?:error|minus)(?:\s|$)/.test(line.className);
    var summary = /queue finished: \d+\/\d+ completed, (\d+) failed/.exec(text);
    if (summary) {
      finished = true;
      if (Number(summary[1]) !== 0) update(percent, 'Instalación fallida. Revisa el log.', 'error');
      else update(100, sent ? 'Instalador lanzado — sigue el progreso en el navegador.' : 'Listo.', 'done');
      return;
    }
    if (error) { update(percent, 'Error en instalación. Revisa el log.', 'error'); return; }
    if (finished) return;
    if (/Autoload: sent \d+ bytes/.test(text)) { sent = true; update(98, 'Abriendo instalador offline en :18183…'); }
    else if (/Staging and sending|Autoload: staging/i.test(text)) update(90, 'Enviando PlayMachine_WebKit.elf…');
    else if (/completed|we are root/i.test(text)) update(75, 'Servicio local listo…');
    else if (/userland ready/i.test(text)) update(30, 'Motor WebKit listo…');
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
    childList: true, subtree: true, characterData: true, attributes: true, attributeFilter: ['class']
  });
})();
