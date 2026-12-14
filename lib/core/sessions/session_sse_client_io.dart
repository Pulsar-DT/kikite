import 'dart:async';
import 'dart:convert';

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

/// IO implementation of SSE streaming using `http.Client.send`.
Stream<SessionSseEvent> openSessionSseStream(
  Uri uri, {
  http.Client? httpClient,
}) {
  late StreamController<SessionSseEvent> controller;
  http.Client? ownedClient;
  StreamSubscription<SessionSseEvent>? sub;
  var cancelled = false;

  void cleanup() {
    cancelled = true;
    unawaited(sub?.cancel());
    sub = null;
    ownedClient?.close();
    ownedClient = null;
  }

  controller = StreamController<SessionSseEvent>(
    onListen: () {
      unawaited(() async {
        final client = httpClient ?? (ownedClient = http.Client());
        try {
          final req = http.Request('GET', uri)
            ..headers['Accept'] = 'text/event-stream'
            ..headers['Cache-Control'] = 'no-cache';
          final resp = await client.send(req);
          if (cancelled) {
            unawaited(
              resp.stream.listen((_) {}, onError: (Object _) {}).cancel(),
            );
            return;
          }
          if (resp.statusCode != 200) {
            unawaited(
              resp.stream.listen((_) {}, onError: (Object _) {}).cancel(),
            );
            controller.addError(
              SessionSseHttpException(resp.statusCode, uri: uri),
            );
            await controller.close();
            return;
          }
          final lines = resp.stream
              .transform(utf8.decoder)
              .transform(const LineSplitter());
          sub = parseSessionSseLineStream(lines).listen(
            (event) {
              if (!controller.isClosed) controller.add(event);
            },
            onError: (Object err, StackTrace st) {
              if (!controller.isClosed) controller.addError(err, st);
            },
            onDone: () {
              if (!controller.isClosed) unawaited(controller.close());
            },
            cancelOnError: false,
          );
        } catch (err, st) {
          if (!cancelled && !controller.isClosed) {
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
