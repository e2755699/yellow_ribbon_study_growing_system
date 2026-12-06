import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Preview-only composition root: owns and disposes one fake Cubit per use case.
/// Production visual widgets never depend on Widgetbook or a fake repository.
class CubitScope<C extends Cubit<S>, S> extends StatelessWidget {
  const CubitScope({super.key, required this.create, required this.child});
  final C Function() create;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      BlocProvider<C>(create: (_) => create(), child: child);
}
