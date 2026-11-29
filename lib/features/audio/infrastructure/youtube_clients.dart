import 'package:youtube_explode_dart/youtube_explode_dart.dart';

/// VisionOS client. Same payload as the one proposed in
/// https://github.com/Hexer10/youtube_explode_dart/pull/388, kept here so the
/// app does not depend on an unreleased third-party fork.
const visionosClient = YoutubeApiClient({
  'context': {
    'client': {
      'clientName': 'VISIONOS',
      'clientVersion': '1.02',
      'deviceMake': 'Apple',
      'deviceModel': 'RealityDevice17,1',
      'userAgent':
          'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) AppleWebKit/605.1.15 '
          '(KHTML, like Gecko) Version/26.0 Safari/605.1.15',
      'osName': 'visionOS',
      'osVersion': '26.5.23O471',
      'hl': 'en',
      'timeZone': 'UTC',
      'utcOffsetMinutes': 0,
    },
  },
}, 'https://www.youtube.com/youtubei/v1/player?prettyPrint=false');

/// A named set of clients passed to `getManifest(ytClients: ...)`.
/// A null [clients] means the library default.
class YoutubeClientSet {
  const YoutubeClientSet(this.name, this.clients);

  final String name;
  final List<YoutubeApiClient>? clients;
}

/// Tried in order. The library default (androidSdkless in 3.1.0) is last
/// because it is the one reported to return 403 for audio streams.
final youtubeClientChain = <YoutubeClientSet>[
  const YoutubeClientSet('visionos', [visionosClient]),
  YoutubeClientSet('ios', [YoutubeApiClient.ios]),
  YoutubeClientSet('androidVr', [YoutubeApiClient.androidVr]),
  YoutubeClientSet('tv', [YoutubeApiClient.tv]),
  const YoutubeClientSet('default', null),
];
