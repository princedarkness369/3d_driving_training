// Bidirectional JSON message bus with the Flutter host (specification 8).
const INBOUND = new Set(['INIT_SCENARIO', 'CONTROL_INPUT']);

export class FlutterBridge {
  constructor() {
    this.handlers = {};
    // Flutter calls window.dtBridge.receive(json) through runJavaScript.
    window.dtBridge = { receive: (raw) => this.receive(raw) };
    // Flutter Web communicates with the embedded iframe via window.postMessage.
    if (typeof window !== 'undefined' && typeof window.addEventListener === 'function') {
      window.addEventListener('message', (event) => {
        const msg = event.data;
        if (msg?.source === 'driving_track_flutter' && typeof msg.data === 'string') {
          this.receive(msg.data);
        }
      });
    }
  }

  get hosted() {
    return Boolean(window.FlutterBridge || window.chrome?.webview || window.parent !== window);
  }

  on(type, handler) { this.handlers[type] = handler; }

  receive(raw) {
    let message;
    try {
      message = JSON.parse(raw);
    } catch {
      return;
    }
    if (!message || !INBOUND.has(message.type) || typeof message.payload !== 'object') return;
    this.handlers[message.type]?.(message.payload);
  }

  send(type, payload) {
    const text = JSON.stringify({ type, payload });
    if (window.FlutterBridge) window.FlutterBridge.postMessage(text);
    else if (window.chrome?.webview) window.chrome.webview.postMessage(text);
    else if (window.parent && window.parent !== window) {
      window.parent.postMessage({ source: 'driving_track_sim', data: text }, '*');
    }
  }
}
