import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

abstract class CommandResult<T> {
  CommandResult() {
    _completion.future.ignore();
  }

  final _completion = Completer<T>();

  Future<T> get result => _completion.future;

  Future<void> completeWith(FutureOr<T> Function() operation) async {
    try {
      _completion.complete(await operation());
    } catch (error, stackTrace) {
      _completion.completeError(error, stackTrace);
    }
  }
}

extension AwaitBlocCommand<E, S> on Bloc<E, S> {
  Future<T> dispatch<T>(CommandResult<T> command) {
    add(command as E);
    return command.result;
  }
}
