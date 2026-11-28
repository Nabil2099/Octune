import 'package:equatable/equatable.dart';

sealed class LoadState<T> extends Equatable {
  const LoadState();

  T? get value => switch (this) {
    Loaded<T>(:final data) => data,
    _ => null,
  };

  bool get isLoading => this is Loading<T>;

  Object? get error => switch (this) {
    LoadFailed<T>(:final cause) => cause,
    _ => null,
  };

  R when<R>({
    required R Function(T) data,
    required R Function() loading,
    required R Function(Object, StackTrace) error,
  }) => switch (this) {
    Loaded<T>(data: final value) => data(value),
    Loading<T>() => loading(),
    LoadFailed<T>(:final cause, :final stackTrace) => error(cause, stackTrace),
  };

  LoadState<R> map<R>(R Function(T) transform) => when(
    data: (data) => Loaded(transform(data)),
    loading: Loading<R>.new,
    error: LoadFailed<R>.new,
  );

  static Future<LoadState<T>> capture<T>(Future<T> Function() load) async {
    try {
      return Loaded(await load());
    } catch (error, stackTrace) {
      return LoadFailed(error, stackTrace);
    }
  }

  @override
  List<Object?> get props => const [];
}

final class Loading<T> extends LoadState<T> {
  const Loading();
}

final class Loaded<T> extends LoadState<T> {
  const Loaded(this.data);
  final T data;

  @override
  List<Object?> get props => [data];
}

final class LoadFailed<T> extends LoadState<T> {
  const LoadFailed(this.cause, this.stackTrace);
  final Object cause;
  final StackTrace stackTrace;

  @override
  List<Object?> get props => [cause, stackTrace];
}
