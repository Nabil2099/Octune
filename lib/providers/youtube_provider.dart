import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../data/youtube/api_client.dart';
import '../data/youtube/yt_stream_repo.dart';

part 'youtube_provider.g.dart';

@Riverpod(keepAlive: true)
YtStreamRepo ytStreamRepo(Ref ref) {
  final client = ref.watch(apiClientProvider);
  final repo = YtStreamRepo(client);
  ref.onDispose(() => repo.dispose());
  return repo;
}

@Riverpod(keepAlive: true)
YtSearchRepo ytSearchRepo(Ref ref) {
  final client = ref.watch(apiClientProvider);
  final repo = YtSearchRepo(client);
  ref.onDispose(() => repo.dispose());
  return repo;
}
