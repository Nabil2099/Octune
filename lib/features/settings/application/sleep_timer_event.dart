sealed class SleepTimerEvent {
  const SleepTimerEvent();
}

final class SleepTimerStarted extends SleepTimerEvent {
  const SleepTimerStarted(this.duration);
  final Duration duration;
}

final class SleepTimerCancelled extends SleepTimerEvent {
  const SleepTimerCancelled();
}

final class SleepTimerTicked extends SleepTimerEvent {
  const SleepTimerTicked(this.endsAt);
  final DateTime endsAt;
}
