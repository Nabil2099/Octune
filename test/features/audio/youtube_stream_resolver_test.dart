import 'package:flutter_test/flutter_test.dart';
import 'package:octune/features/audio/infrastructure/youtube_clients.dart';
import 'package:octune/features/audio/infrastructure/youtube_stream_resolver.dart';

ResolvedYoutubeAudio _audio(String url, {int bitrate = 128000}) =>
    ResolvedYoutubeAudio(Uri.parse(url), 'm4a', bitrate);

void main() {
  const chain = [YoutubeClientSet('a', null), YoutubeClientSet('b', null)];
  const id = 'dQw4w9WgXcQ';

  test(
    'falls through to the next client when the first URL is rejected',
    () async {
      final resolver = YoutubeStreamResolver(
        clientChain: chain,
        fetchCandidates:
            (_, set) async => [_audio('https://${set.name}.example/audio')],
        validateUrl: (uri) async => uri.host == 'b.example',
      );
      final result = await resolver.resolve(id);
      expect(result.uri.host, 'b.example');
      resolver.dispose();
    },
  );

  test(
    'tries the second best URL of a client before changing client',
    () async {
      final resolver = YoutubeStreamResolver(
        clientChain: chain,
        fetchCandidates:
            (_, set) async => [
              _audio('https://${set.name}.example/best', bitrate: 256000),
              _audio('https://${set.name}.example/second', bitrate: 128000),
            ],
        validateUrl: (uri) async => uri.path == '/second',
      );
      final result = await resolver.resolve(id);
      expect(result.uri.toString(), 'https://a.example/second');
      resolver.dispose();
    },
  );

  test('a client that throws does not stop the chain', () async {
    final resolver = YoutubeStreamResolver(
      clientChain: chain,
      fetchCandidates: (_, set) async {
        if (set.name == 'a') throw StateError('boom');
        return [_audio('https://b.example/audio')];
      },
      validateUrl: (_) async => true,
    );
    final result = await resolver.resolve(id);
    expect(result.uri.host, 'b.example');
    resolver.dispose();
  });

  test('throws with the per-client failures when nothing plays', () async {
    final resolver = YoutubeStreamResolver(
      clientChain: chain,
      fetchCandidates:
          (_, set) async => [_audio('https://${set.name}.example/audio')],
      validateUrl: (_) async => false,
    );
    await expectLater(
      resolver.resolve(id),
      throwsA(
        isA<StateError>().having(
          (e) => e.message,
          'message',
          allOf(contains('a:unplayable-url'), contains('b:unplayable-url')),
        ),
      ),
    );
    resolver.dispose();
  });

  test('rejects an invalid video id', () async {
    final resolver = YoutubeStreamResolver(clientChain: chain);
    await expectLater(resolver.resolve('bad'), throwsFormatException);
    resolver.dispose();
  });
}
