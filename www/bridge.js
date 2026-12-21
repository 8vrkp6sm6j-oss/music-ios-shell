/* appBridge 前端封装：原生壳里通过 webkit.messageHandlers.appBridge 与
 * 原生文档目录桥梁通信；非原生壳（浏览器/旧壳）下 available=false，静默回退。 */
(function () {
  var hasBridge = !!(window.webkit && window.webkit.messageHandlers &&
                     window.webkit.messageHandlers.appBridge);
  var reqSeq = 0;
  var callbacks = {};

  window.__bridgeReply = function (reqId, payload) {
    var cb = callbacks[reqId];
    if (cb) { delete callbacks[reqId]; cb(payload || { ok: false }); }
  };

  function abToB64(ab) {
    var bytes = new Uint8Array(ab), bin = "", CHUNK = 0x8000;
    for (var i = 0; i < bytes.length; i += CHUNK) {
      bin += String.fromCharCode.apply(null, bytes.subarray(i, i + CHUNK));
    }
    return btoa(bin);
  }
  function b64ToAb(b64) {
    var bin = atob(b64), bytes = new Uint8Array(bin.length);
    for (var i = 0; i < bin.length; i++) bytes[i] = bin.charCodeAt(i);
    return bytes.buffer;
  }

  function call(action, extra, timeoutMs) {
    return new Promise(function (resolve) {
      if (!hasBridge) { resolve({ ok: false, bridge: false }); return; }
      var reqId = "r" + (++reqSeq);
      callbacks[reqId] = resolve;
      var msg = Object.assign({ reqId: reqId, action: action }, extra || {});
      try {
        window.webkit.messageHandlers.appBridge.postMessage(msg);
      } catch (e) {
        delete callbacks[reqId];
        resolve({ ok: false, error: String(e) });
        return;
      }
      setTimeout(function () {
        if (callbacks[reqId]) {
          delete callbacks[reqId];
          resolve({ ok: false, timeout: true });
        }
      }, timeoutMs || 8000);
    });
  }

  window.appBridge = {
    available: hasBridge,
    // 存：id + Blob + 元数据
    save: function (id, blob, meta) {
      return blob.arrayBuffer().then(function (ab) {
        return call("save", {
          id: id,
          name: (meta && meta.name) || "",
          artist: (meta && meta.artist) || "",
          mime: (meta && meta.mime) || blob.type || "audio/mpeg",
          data: abToB64(ab)
        }, 30000);
      });
    },
    // 读：返回 { ok, data(base64), name, artist, mime, size }
    load: function (id) { return call("load", { id: id }, 15000); },
    exists: function (id) { return call("exists", { id: id }); },
    list: function () { return call("list", {}); },
    remove: function (id) { return call("delete", { id: id }); },
    b64ToAb: b64ToAb
  };
})();
