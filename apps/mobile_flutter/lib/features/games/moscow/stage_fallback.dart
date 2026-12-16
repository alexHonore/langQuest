import 'package:flutter/widgets.dart';

import 'neighborhood.dart';
import 'preferences.dart';

class StreetStage extends StatelessWidget {
  const StreetStage({super.key, required this.look, required this.child, this.world, this.saver = false, this.turn = false});
  final Look look;
  final Widget child;
  final Neighborhood? world;
  final bool saver, turn;
  @override
  Widget build(BuildContext context) => child;
}
