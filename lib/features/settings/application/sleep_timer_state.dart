import 'package:equatable/equatable.dart';

final class SleepTimerState extends Equatable {
  const SleepTimerState({this.timeLeft = Duration.zero, this.isActive = false});
  final Duration timeLeft;
  final bool isActive;

  @override
  List<Object?> get props => [timeLeft, isActive];
}
