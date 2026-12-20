import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:http/http.dart' as http;

import 'session_sse_watchdog.dart';
import 'shared_session_models.dart';

/// Web implementation of SSE streaming using the browser's native `EventSource`.
Stream<SessionSseEvent> openSessionSseStream(
  Uri uri, {
  http.Client? httpClient,
  Map<String, String>? headers,
  Duration? inactivityTimeout = kDefaultSseInactivityTimeout,
}) {
  late StreamController<SessionSseEvent> controller;
  JSObject? eventSource;
  SseInactivityWatchdog? watchdog;
  var cancelled = false;

  void cleanup() {
    if (cancelled) return;
    cancelled = true;
    watchdog?.dispose();
    watchdog = null;
    eventSource?.callMethod<JSAny?>('close'.toJS);
    eventSource = null;
  }

  controller = StreamController<SessionSseEvent>(
    onListen: () {
      try {
        final ctor = globalContext['EventSource'] as JSFunction?;
        if (ctor == null) {
          controller.addError(
            UnsupportedError('EventSource is not available in this browser'),
          );
          unawaited(controller.close());
          return;
        }
        final es = ctor.callAsConstructor<JSObject>(uri.toString().toJS);
        eventSource = es;

        watchdog = SseInactivityWatchdog(
          timeout: inactivityTimeout,
          onTimeout: (err) {
            if (cancelled || controller.isClosed) return;
            if (controller.hasListener) {
              controller.addError(err);
            }
            cleanup();
            if (!controller.isClosed) {
              unawaited(controller.close());
            }
          },
        )..reset();

        final onOpen = ((JSAny? _) {
          if (!cancelled) {
            watchdog?.reset();
          }
        }).toJS;
        es['onopen'] = onOpen;

        final onMessage = ((JSAny? _) {
          if (!cancelled) {
            watchdog?.reset();
          }
        }).toJS;
        es['onmessage'] = onMessage;

        void bindEvent(String name) {
          final handler = ((JSObject evt) {
            if (cancelled) return;
            watchdog?.reset();
            final rawData = (evt['data'] as JSString?)?.toDart ?? '';
            final parsed = SessionSseEvent.parse(name, rawData);
            if (parsed != null && !controller.isClosed) {
              controller.add(parsed);
            }
          }).toJS;
          es.callMethod<JSAny?>('addEventListener'.toJS, name.toJS, handler);
        }

        bindEvent('snapshot');
        bindEvent('state');
        bindEvent('ping');
        bindEvent('closed');

        final onError = ((JSAny? _) {
          if (!cancelled && !controller.isClosed) {
            controller.addError(StateError('EventSource connection dropped'));
            cleanup();
            unawaited(controller.close());
          }
        }).toJS;
        es['onerror'] = onError;
      } catch (err, st) {
        cleanup();
        if (!controller.isClosed) {
          controller.addError(err, st);
          unawaited(controller.close());
        }
      }
    },
    onCancel: cleanup,
  );

  return controller.stream;
}
