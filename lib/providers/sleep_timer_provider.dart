import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'now_playing_provider.dart';

part 'sleep_timer_provider.g.dart';

class SleepTimerState {
  final Duration timeLeft;
  final bool isActive;

  const SleepTimerState({required this.timeLeft, required this.isActive});
}

@Riverpod(keepAlive: true)
class SleepTimerNotifier extends _$SleepTimerNotifier {
  Timer? _timer;

  @override
  SleepTimerState build() {
    ref.onDispose(() {
      _timer?.cancel();
    });
    return const SleepTimerState(timeLeft: Duration.zero, isActive: false);
  }

  void startTimer(Duration duration) {
    _timer?.cancel();
    state = SleepTimerState(timeLeft: duration, isActive: true);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (state.timeLeft.inSeconds <= 1) {
        _stopAndPause();
      } else {
        state = SleepTimerState(
          timeLeft: state.timeLeft - const Duration(seconds: 1),
          isActive: true,
        );
      }
    });
  }

  void cancelTimer() {
    _timer?.cancel();
    state = const SleepTimerState(timeLeft: Duration.zero, isActive: false);
  }

  void _stopAndPause() {
    _timer?.cancel();
    state = const SleepTimerState(timeLeft: Duration.zero, isActive: false);

    final nowPlayingNotifier = ref.read(nowPlayingProvider.notifier);
    final isPlaying = ref.read(nowPlayingProvider).isPlaying;

    if (isPlaying) {
      nowPlayingNotifier.togglePlayPause();
    }
  }
}
