import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'shared_session_models.dart';

/// Typed HTTP status error emitted when an SSE endpoint returns a non-200 status.
class SessionSseHttpException implements Exception {
  const SessionSseHttpException(this.statusCode, {this.uri});

  final int statusCode;
  final Uri? uri;

  @override
  String toString() => 'SessionSseHttpException(HTTP $statusCode)';
}

bool _isExpectedSseDisconnectError(Object err) =>
    err is http.ClientException ||
    err is HttpException ||
    err is SocketException;

/// IO implementation of SSE streaming using `http.Client.send`.
Stream<SessionSseEvent> openSessionSseStream(
  Uri uri, {
  http.Client? httpClient,
  Map<String, String>? headers,
  Duration? inactivityTimeout = const Duration(seconds: 45),
}) {
  late StreamController<SessionSseEvent> controller;
  http.Client? ownedClient;
  StreamSubscription<List<int>>? rawSub;
  StreamController<List<int>>? byteCtrl;
  StreamSubscription<SessionSseEvent>? sub;
  Timer? watchdog;
  var cancelled = false;

  void cleanup() {
    if (cancelled) return;
    cancelled = true;
    watchdog?.cancel();
    watchdog = null;
    unawaited(
      rawSub
          ?.cancel()
          .catchError((Object _) {}, test: _isExpectedSseDisconnectError)
          .catchError((Object _) {}),
    );
    rawSub = null;
    final bytes = byteCtrl;
    byteCtrl = null;
    if (bytes != null && !bytes.isClosed) {
      unawaited(bytes.close().catchError((Object _) {}));
    }
    unawaited(
      sub
          ?.cancel()
          .catchError((Object _) {}, test: _isExpectedSseDisconnectError)
          .catchError((Object _) {}),
    );
    sub = null;
    final clientToClose = ownedClient;
    ownedClient = null;
    if (clientToClose != null) {
      try {
        clientToClose.close();
      } catch (err) {
        if (!_isExpectedSseDisconnectError(err)) {
          // Intentional teardown: never leak close errors into the zone.
        }
      }
    }
  }

  void resetWatchdog() {
    watchdog?.cancel();
    watchdog = null;
    if (cancelled || inactivityTimeout == null || inactivityTimeout <= Duration.zero) {
      return;
    }
    watchdog = Timer(inactivityTimeout, () {
      if (cancelled || controller.isClosed) return;
      final err = TimeoutException(
        'SSE stream inactive for ${inactivityTimeout.inSeconds}s',
        inactivityTimeout,
      );
      if (controller.hasListener) {
        controller.addError(err);
      }
      cleanup();
      if (!controller.isClosed) {
        unawaited(controller.close());
      }
    });
  }

  controller = StreamController<SessionSseEvent>(
    onListen: () {
      unawaited(() async {
        final client = httpClient ?? (ownedClient = http.Client());
        try {
          final req = http.Request('GET', uri)
            ..headers['Accept'] = 'text/event-stream'
            ..headers['Accept-Encoding'] = 'identity'
            ..headers['Cache-Control'] = 'no-cache';
          if (headers != null && headers.isNotEmpty) {
            req.headers.addAll(headers);
          }
          resetWatchdog();
          final resp = await client.send(req);
          if (cancelled) {
            unawaited(
              resp.stream
                  .listen((_) {}, onError: (Object _) {})
                  .cancel()
                  .catchError((Object _) {}),
            );
            return;
          }
          if (resp.statusCode != 200) {
            watchdog?.cancel();
            watchdog = null;
            unawaited(
              resp.stream
                  .listen((_) {}, onError: (Object _) {})
                  .cancel()
                  .catchError((Object _) {}),
            );
            if (!cancelled && !controller.isClosed && controller.hasListener) {
              controller.addError(
                SessionSseHttpException(resp.statusCode, uri: uri),
              );
              await controller.close();
            }
            return;
          }
          final bytes = StreamController<List<int>>();
          byteCtrl = bytes;
          final lines = bytes.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter());
          sub = parseSessionSseLineStream(lines).listen(
            (event) {
              resetWatchdog();
              if (!cancelled && !controller.isClosed) controller.add(event);
            },
            onError: (Object err, StackTrace st) {
              if (cancelled ||
                  controller.isClosed ||
                  !controller.hasListener) {
                return;
              }
              controller.addError(err, st);
            },
            onDone: () {
              watchdog?.cancel();
              watchdog = null;
              if (!cancelled && !controller.isClosed) {
                unawaited(controller.close());
              }
            },
            cancelOnError: false,
          );
          rawSub = resp.stream.listen(
            (chunk) {
              if (chunk.isNotEmpty) {
                resetWatchdog();
              }
              if (!cancelled && !bytes.isClosed) {
                bytes.add(chunk);
              }
            },
            onError: (Object err, StackTrace st) {
              watchdog?.cancel();
              watchdog = null;
              if (cancelled && _isExpectedSseDisconnectError(err)) {
                return;
              }
              if (!cancelled && !bytes.isClosed) {
                bytes.addError(err, st);
              }
            },
            onDone: () {
              watchdog?.cancel();
              watchdog = null;
              if (!bytes.isClosed) {
                unawaited(bytes.close().catchError((Object _) {}));
              }
            },
            cancelOnError: false,
          );
        } catch (err, st) {
          watchdog?.cancel();
          watchdog = null;
          if (cancelled && _isExpectedSseDisconnectError(err)) {
            return;
          }
          if (!cancelled && !controller.isClosed && controller.hasListener) {
            controller.addError(err, st);
            await controller.close();
          }
        }
      }());
    },
    onCancel: cleanup,
  );

  return controller.stream;
}
