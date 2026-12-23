(function () {
  'use strict';
  var status = document.getElementById('status');
  var repair = document.getElementById('repair');
  var cache = window.applicationCache;
  var installing = false;
  var failed = false;
  var downloading = false;
  var version = (document.body && document.body.getAttribute('data-version')) || '';
  var progress = document.getElementById('progress');
  var percent = document.getElementById('percent');
  var cacheReady = false;
  var detail = document.getElementById('detail');
  var progressBar = document.getElementById('progressBar');
  var logContainer = document.getElementById('logContainer');
  var repairOverlay = document.getElementById('cacheCorruptOverlay');
  var logPos = 0;
  var logXhr = null;
  var logsStopped = false;

  function setProgress(value) {
    progress.className = 'progress';
    progress.setAttribute('aria-valuenow', value);
    progressBar.style.webkitTransform = 'scaleX(' + value / 100 + ')';
    progressBar.style.transform = 'scaleX(' + value / 100 + ')';
    percent.textContent = value + '%';
  }

  function appendLog(message) {
    logContainer.hidden = false;
    logContainer.textContent += message;
    if (logContainer.textContent.length > 16384) {
      logContainer.textContent = logContainer.textContent.slice(-12000);
    }
    logContainer.scrollTop = logContainer.scrollHeight;
  }

  function stopLogs() {
    logsStopped = true;
    if (logXhr) logXhr.abort();
  }

  function pollLogs() {
    if (logsStopped) return;
    logXhr = new XMLHttpRequest();
    logXhr.open('GET', '/logs?pos=' + logPos, true);
    logXhr.timeout = 5000;
    logXhr.onload = function () {
      if (logsStopped) return;
      if (logXhr.status === 200) {
        if (logXhr.responseText) appendLog(logXhr.responseText);
        var nextPos = parseInt(logXhr.getResponseHeader('X-Log-Pos'), 10);
        if (!isNaN(nextPos)) logPos = nextPos;
      }
      setTimeout(pollLogs, logXhr.status === 200 ? 120 : 1000);
    };
    logXhr.onerror = logXhr.ontimeout = function () {
      if (!logsStopped) setTimeout(pollLogs, 1000);
    };
    logXhr.send();
  }

  document.getElementById('cancelRepair').onclick = function () {
    repairOverlay.hidden = true;
  };

  var match = /PlayStation 5\/(\d+\.\d+)/.exec(navigator.userAgent);
  var params = typeof location !== 'undefined' && location.search ? new URLSearchParams(location.search) : null;
  var fwArg = params ? params.get('fw') : null;
  if (!match && fwArg) {
    match = ['PlayStation 5/' + fwArg, fwArg];
  }
  var fw = match ? parseFloat(match[1]) : 0;
  var supported = !match || (fw >= 3.00 && fw <= 13.60);

  function fail(message, offerRepair) {
    failed = true;
    stopLogs();
    status.textContent = message;
    status.className = 'status error';
    detail.textContent = '';
    progress.className = 'progress error';
    logContainer.className = 'logs error';
    repair.hidden = offerRepair === false;
    repairOverlay.hidden = repair.hidden;
  }

  function install() {
    if (failed || cacheReady || installing) return;
    cacheReady = true;
    installing = true;
    setProgress(100);
    status.textContent = 'Instalando icono Play Machine (PMCH00001)…';
    detail.textContent = 'Caché offline verificado en :18183. Registrando app en el inicio…';
    fetch('/app/' + version + '/__complete__')
      .then(function (response) { return response.text(); })
      .then(function (marker) {
        if (marker.trim() !== version) throw new Error('Caché incompleto. Vuelve a ejecutar el instalador.');
        return fetch('/install');
      })
      .then(function (response) {
        if (!response.ok) throw new Error('Error al instalar PMCH00001. Reintenta el instalador.');
        try {
          window.localStorage.removeItem('pmch_pending');
        } catch (error) { }
        stopLogs();
        status.textContent = 'Play Machine instalado correctamente';
        status.className = 'status success';
        progress.className = 'progress success';
        detail.textContent = 'Reinicia la PS5 en frío y abre "Play Machine" desde el menú principal para arrancar Linux limpio.';
      })
      .catch(function (error) { fail(error.message); });
  }

  repair.onclick = function () {
    var msg = 'ADVERTENCIA: Limpiar datos de WebKit borrará el caché offline de TODAS las apps WebKit (incluyendo WKAL00001 y LITE00001). ¿Continuar?';
    if (!confirm(msg)) return;
    stopLogs();
    repair.disabled = true;
    status.textContent = 'Limpiando datos de WebKit…';
    document.getElementById('repairMessage').textContent = status.textContent;
    fetch('/clear-webkit-data?confirm=all-webkit-apps').then(function (response) {
      if (!response.ok) throw new Error('No se pudieron limpiar los datos de WebKit.');
      status.textContent = 'Datos de WebKit limpiados. Reabriendo instalador…';
      document.getElementById('repairMessage').textContent = status.textContent;
    }).catch(function (error) {
      status.textContent = error.message;
      document.getElementById('repairMessage').textContent = error.message;
      repair.disabled = false;
    });
  };

  if (!supported) {
    status.textContent = 'Firmware no soportado: ' + match[1];
    status.className = 'status error';
    detail.textContent = 'Soportado: PS5 FW 3.00–13.60.';
    progress.hidden = true;
    percent.hidden = true;
    fetch('/exit').catch(function () { });
    return;
  }

  if (!cache) {
    status.textContent = 'Este navegador no soporta AppCache offline.';
    detail.textContent = '';
    progress.hidden = true;
    return;
  }

  pollLogs();
  cache.addEventListener('downloading', function () {
    downloading = true;
    appendLog('[AppCache] Descargando archivos offline de Play Machine (:18183)...\n');
  });
  cache.addEventListener('progress', function (event) {
    if (failed || cacheReady) return;
    if (event.total > 0) {
      var value = Math.min(99, Math.round(event.loaded * 100 / event.total));
      setProgress(value);
    } else {
      progress.removeAttribute('aria-valuenow');
      progressBar.style.webkitTransform = 'scaleX(1)';
      progressBar.style.transform = 'scaleX(1)';
      percent.textContent = 'Descargando…';
    }
  });
  cache.addEventListener('cached', function () { downloading = false; install(); });
  cache.addEventListener('noupdate', function () { downloading = false; install(); });
  cache.addEventListener('updateready', function () {
    if (installing || failed || cacheReady) return;
    downloading = false;
    if (cache.status === cache.UPDATEREADY) {
      try { cache.swapCache(); } catch (error) { }
    }
    install();
  });
  cache.addEventListener('error', function () {
    if (failed || cacheReady || installing) return;
    if (downloading) fail('Error al descargar AppCache. Reintenta el instalador.');
    else fail('No se pudo verificar el caché offline. Reintenta el instalador.', false);
  });
  cache.addEventListener('obsolete', function () {
    if (failed || cacheReady || installing) return;
    status.textContent = 'Manifiesto obsoleto. Vuelve a ejecutar el instalador.';
  });
  setTimeout(function () {
    if (!cacheReady && !failed) {
      status.textContent = 'El caché está tardando más de lo normal';
      detail.textContent = 'Mantén esta página abierta o vuelve a ejecutar el instalador.';
    }
  }, 120000);
})();
