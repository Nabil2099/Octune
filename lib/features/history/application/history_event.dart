import '../../../core/state/command_result.dart';

sealed class HistoryEvent {
  const HistoryEvent();
}

final class HistoryStarted extends HistoryEvent {
  const HistoryStarted();
}

final class ListeningStatsRequested extends HistoryEvent {
  const ListeningStatsRequested();
}

final class RecentSearchesCleared extends CommandResult<void>
    implements HistoryEvent {}
