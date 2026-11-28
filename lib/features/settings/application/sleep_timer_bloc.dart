import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../audio/application/player_bloc.dart';
import '../../audio/application/player_event.dart';
import 'sleep_timer_event.dart';
import 'sleep_timer_state.dart';

class SleepTimerBloc extends Bloc<SleepTimerEvent, SleepTimerState> {
  SleepTimerBloc(this._player) : super(const SleepTimerState()) {
    on<SleepTimerStarted>((event, emit) {
      _timer?.cancel();
      final endsAt = DateTime.now().add(event.duration);
      _endsAt = endsAt;
      emit(SleepTimerState(timeLeft: event.duration, isActive: true));
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        add(SleepTimerTicked(endsAt));
      });
    });
    on<SleepTimerCancelled>((event, emit) {
      _cancel();
      emit(const SleepTimerState());
    });
    on<SleepTimerTicked>((event, emit) {
      if (event.endsAt != _endsAt) return;
      final remaining = event.endsAt.difference(DateTime.now());
      if (remaining <= const Duration(milliseconds: 100)) {
        _cancel();
        emit(const SleepTimerState());
        if (_player.state.isPlaying && !_player.isClosed) {
          _player.add(PauseRequested());
        }
      } else {
        emit(
          SleepTimerState(
            timeLeft: Duration(
              seconds: (remaining.inMilliseconds / 1000).ceil(),
            ),
            isActive: true,
          ),
        );
      }
    });
  }

  final PlayerBloc _player;
  Timer? _timer;
  DateTime? _endsAt;

  void _cancel() {
    _timer?.cancel();
    _endsAt = null;
  }

  @override
  Future<void> close() {
    _cancel();
    return super.close();
  }
}
