import 'dart:async';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'musicbrainz_seeding.dart';
import 'musicbrainz_tagger_listener.dart';

bool get isMusicBrainzTaggerListenerSupported => false;

MusicBrainzTaggerListener createPlatformMusicBrainzTaggerListener() =>
    _WebMusicBrainzTaggerListener();

class _WebMusicBrainzTaggerListener implements MusicBrainzTaggerListener {
  final StreamController<MusicBrainzTaggerEvent> _eventsController =
      StreamController<MusicBrainzTaggerEvent>.broadcast();
  final StreamController<MusicBrainzOAuthRedirect> _oauthRedirectsController =
      StreamController<MusicBrainzOAuthRedirect>.broadcast();

  @override
  bool get isRunning => false;

  @override
  int? get boundPort => null;

  @override
  Stream<MusicBrainzTaggerEvent> get events => _eventsController.stream;

  @override
  Stream<MusicBrainzOAuthRedirect> get oauthRedirects =>
      _oauthRedirectsController.stream;

  @override
  Future<int> start({int port = MusicBrainzTaggerListener.defaultPort}) async {
    throw UnsupportedError(
      'MusicBrainz localhost Tagger listener is not supported on Web',
    );
  }

  @override
  Uri? registerOneShotSeedPost(
    Map<String, String> fields, {
    String path = '/release/add',
    int? taggerPort,
  }) => null;

  @override
  Future<void> stop() async {}

  @override
  Future<void> dispose() async {
    if (!_eventsController.isClosed) {
      await _eventsController.close();
    }
    if (!_oauthRedirectsController.isClosed) {
      await _oauthRedirectsController.close();
    }
  }
}

/// On Web, creates a temporary hidden `<form method="POST" target="_blank">`
/// in the DOM and submits it directly so MusicBrainz `/release/add` receives a
/// real HTTP `POST` body without needing a loopback server.
Future<bool> launchPlatformMusicBrainzSeedPost({
  required Map<String, String> fields,
  String path = '/release/add',
  int? taggerPort,
  MusicBrainzTaggerListener? activeListener,
  required Future<bool> Function(Uri uri) launchUri,
}) async {
  try {
    final doc = globalContext['document'] as JSObject?;
    final body = doc?['body'] as JSObject?;
    if (doc == null || body == null) return false;

    final actionUri = buildMusicBrainzSeedActionUri(
      path,
      taggerPort: taggerPort,
    );
    final form = doc.callMethod<JSObject>('createElement'.toJS, 'form'.toJS);
    form['method'] = 'POST'.toJS;
    form['action'] = actionUri.toString().toJS;
    form['target'] = '_blank'.toJS;
    form['style'] = 'display:none'.toJS;

    for (final entry in fields.entries) {
      final input =
          doc.callMethod<JSObject>('createElement'.toJS, 'input'.toJS);
      input['type'] = 'hidden'.toJS;
      input['name'] = entry.key.toJS;
      input['value'] = entry.value.toJS;
      form.callMethod<JSAny?>('appendChild'.toJS, input);
    }

    body.callMethod<JSAny?>('appendChild'.toJS, form);
    form.callMethod<JSAny?>('submit'.toJS);
    body.callMethod<JSAny?>('removeChild'.toJS, form);
    return true;
  } catch (_) {
    return false;
  }
}

Future<MusicBrainzOAuthCallbackReceiver?>
startPlatformEphemeralMusicBrainzOAuthReceiver() async => null;
